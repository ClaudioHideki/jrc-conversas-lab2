import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { ref } from 'vue';
import API from 'dashboard/api/jrcContactCenterTeamQueues';
import TeamQueueLinksPanel from './TeamQueueLinksPanel.vue';

const mocks = vi.hoisted(() => ({ user: null }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => mocks.user,
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcContactCenterTeamQueues', () => ({
  default: { show: vi.fn(), candidates: vi.fn(), update: vi.fn() },
}));
enableAutoUnmount(afterEach);

const queue = (id, values = {}) => ({
  id,
  name: `SYNTHETIC queue ${id}`,
  unit_name: 'SYNTHETIC unit',
  eligible: true,
  reason: null,
  ...values,
});
const state = (queues = [], revision = 'original') => ({
  data: { item: { id: '4', revision, queues } },
});
const page = (items, values = {}) => ({
  data: { items, meta: { page: 1, pages: 1, total: items.length, ...values } },
});
const mountPanel = () =>
  mount(TeamQueueLinksPanel, {
    props: { accountId: '1', teamId: '4' },
  });
const selectAndReview = async wrapper => {
  await wrapper.get('[data-team-queue-candidate="20"]').setValue(true);
  await wrapper.get('[data-team-queues-review]').setValue(true);
};

beforeEach(() => {
  vi.clearAllMocks();
  mocks.user = ref({
    id: 8,
    accounts: [{ id: 1, role: 'administrator', permissions: [] }],
  });
  API.show.mockResolvedValue(state());
  API.candidates.mockResolvedValue(page([queue('20'), queue('21')]));
  API.update.mockResolvedValue(state([queue('20')], 'saved'));
});

describe('explicit native team queue composition', () => {
  it('reads only explicit links and does not create a default or act on another native resource', async () => {
    const wrapper = mountPanel();
    await flushPromises();
    expect(API.show).toHaveBeenCalledExactlyOnceWith('1', '4');
    expect(API.candidates).toHaveBeenCalledExactlyOnceWith('1', '4', {
      q: '',
      page: 1,
    });
    expect(wrapper.findAll('[data-team-queue-selected]')).toHaveLength(0);
    expect(wrapper.get('[data-team-queues-save]').element.disabled).toBe(true);
    expect(API.update).not.toHaveBeenCalled();
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER_TEAMS.LIMITS');
  });

  it('sends only the reviewed explicit IDs and revision, then clears the review after saving', async () => {
    const wrapper = mountPanel();
    await flushPromises();
    await wrapper.get('[data-team-queue-candidate="20"]').setValue(true);
    expect(wrapper.get('[data-team-queues-save]').element.disabled).toBe(true);
    await wrapper.get('[data-team-queues-review]').setValue(true);
    await wrapper.get('[data-team-queues-save]').trigger('click');
    await flushPromises();
    expect(API.update).toHaveBeenCalledExactlyOnceWith(
      '1',
      '4',
      ['20'],
      'original'
    );
    expect(wrapper.get('[data-team-queues-review]').element.checked).toBe(
      false
    );
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER_TEAMS.SAVED');
    expect(wrapper.emitted('changed')).toHaveLength(1);
    await wrapper.get('[data-team-queue-candidate="21"]').setValue(true);
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER_TEAMS.SAVED');
    expect(wrapper.get('[data-team-queues-save]').element.disabled).toBe(true);
  });

  it('preserves selected queues across filtered pages without treating the visible page as the entire selection', async () => {
    API.candidates.mockResolvedValueOnce(
      page([queue('20')], { pages: 2, total: 2 })
    );
    API.candidates.mockResolvedValueOnce(
      page([queue('21')], { page: 2, pages: 2, total: 2 })
    );
    const wrapper = mountPanel();
    await flushPromises();
    await wrapper.get('[data-team-queue-candidate="20"]').setValue(true);
    await wrapper.get('[data-team-queues-next]').trigger('click');
    await flushPromises();
    await wrapper.get('[data-team-queue-candidate="21"]').setValue(true);
    expect(wrapper.findAll('[data-team-queue-selected]')).toHaveLength(2);
    await wrapper.get('[data-team-queues-review]').setValue(true);
    await wrapper.get('[data-team-queues-save]').trigger('click');
    expect(API.update).toHaveBeenCalledWith('1', '4', ['20', '21'], 'original');
  });

  it('blocks adding an ineligible queue while permitting removal of an existing inactive link', async () => {
    const inactive = queue('20', { eligible: false, reason: 'inactive_queue' });
    API.show.mockResolvedValue(state([inactive]));
    API.candidates.mockResolvedValue(
      page([
        inactive,
        queue('21', { eligible: false, reason: 'incompatible_scope' }),
      ])
    );
    const wrapper = mountPanel();
    await flushPromises();
    expect(
      wrapper.get('[data-team-queue-candidate="21"]').element.disabled
    ).toBe(true);
    expect(
      wrapper.get('[data-team-queue-candidate="20"]').element.disabled
    ).toBe(false);
    await wrapper.get('[data-team-queues-review]').setValue(true);
    expect(wrapper.get('[data-team-queues-save]').element.disabled).toBe(true);
    await wrapper.get('[data-team-queue-remove="20"]').trigger('click');
    await wrapper.get('[data-team-queues-review]').setValue(true);
    await wrapper.get('[data-team-queues-save]').trigger('click');
    expect(API.update).toHaveBeenCalledWith('1', '4', [], 'original');
  });

  it('preserves the draft on conflict and requires a refreshed revision and another explicit review', async () => {
    API.update.mockRejectedValueOnce({ response: { status: 409 } });
    const wrapper = mountPanel();
    await flushPromises();
    await selectAndReview(wrapper);
    await wrapper.get('[data-team-queues-save]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-team-queue-selected="20"]').exists()).toBe(true);
    expect(wrapper.get('[data-team-queues-save]').element.disabled).toBe(true);
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER_TEAMS.CONFLICT');
    API.show.mockResolvedValueOnce(state([queue('21')], 'new-revision'));
    await wrapper.get('[data-team-queues-reload]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-team-queue-selected="20"]').exists()).toBe(true);
    expect(wrapper.find('[data-team-queue-selected="21"]').exists()).toBe(
      false
    );
    expect(wrapper.get('[data-team-queues-current]').text()).toContain(
      'SYNTHETIC queue 21'
    );
    expect(wrapper.get('[data-team-queues-review]').element.checked).toBe(
      false
    );
    await wrapper.get('[data-team-queues-review]').setValue(true);
    await wrapper.get('[data-team-queues-save]').trigger('click');
    expect(API.update).toHaveBeenLastCalledWith(
      '1',
      '4',
      ['20'],
      'new-revision'
    );
  });

  it.each([undefined, 408, 503])(
    'does not repeat an uncertain write (%s) before the current state is explicitly refreshed',
    async status => {
      API.update.mockRejectedValueOnce({
        response: status ? { status } : undefined,
      });
      const wrapper = mountPanel();
      await flushPromises();
      await selectAndReview(wrapper);
      await wrapper.get('[data-team-queues-save]').trigger('click');
      await flushPromises();
      expect(wrapper.text()).toContain('JRC_CONTACT_CENTER_TEAMS.UNCERTAIN');
      expect(wrapper.get('[data-team-queues-save]').element.disabled).toBe(
        true
      );
      expect(wrapper.find('[data-team-queue-selected="20"]').exists()).toBe(
        true
      );
      expect(API.update).toHaveBeenCalledTimes(1);
    }
  );

  it('invalidates off-page candidate metadata after a conflict and requires a fresh review of that selected queue', async () => {
    API.candidates.mockResolvedValueOnce(
      page([queue('20')], { page: 1, pages: 2, total: 2 })
    );
    const wrapper = mountPanel();
    await flushPromises();
    await selectAndReview(wrapper);
    API.candidates.mockResolvedValueOnce(
      page([queue('21')], { page: 2, pages: 2, total: 2 })
    );
    await wrapper.get('[data-team-queues-next]').trigger('click');
    await flushPromises();
    API.update.mockRejectedValueOnce({ response: { status: 409 } });
    await wrapper.get('[data-team-queues-save]').trigger('click');
    await flushPromises();
    API.show.mockResolvedValueOnce(state([], 'fresh-revision'));
    API.candidates.mockResolvedValueOnce(
      page([queue('21')], { page: 2, pages: 2, total: 2 })
    );
    await wrapper.get('[data-team-queues-reload]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-team-queue-selected="20"]').text()).toContain(
      'JRC_CONTACT_CENTER_TEAMS.REASONS.unverified'
    );
    await wrapper.get('[data-team-queues-review]').setValue(true);
    expect(wrapper.get('[data-team-queues-save]').element.disabled).toBe(true);
    API.candidates.mockResolvedValueOnce(
      page([queue('20', { unit_name: 'SYNTHETIC new unit' })], {
        page: 1,
        pages: 2,
        total: 2,
      })
    );
    await wrapper.get('[data-team-queues-previous]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-team-queue-selected="20"]').text()).toContain(
      'SYNTHETIC new unit'
    );
    expect(wrapper.get('[data-team-queues-review]').element.checked).toBe(
      false
    );
    expect(wrapper.get('[data-team-queues-save]').element.disabled).toBe(true);
    await wrapper.get('[data-team-queues-review]').setValue(true);
    await wrapper.get('[data-team-queues-save]').trigger('click');
    await flushPromises();
    expect(API.update).toHaveBeenLastCalledWith(
      '1',
      '4',
      ['20'],
      'fresh-revision'
    );
    expect(API.update).toHaveBeenCalledTimes(2);
  });

  it('requires new source data after the server rejects a newly ineligible queue', async () => {
    API.update.mockRejectedValueOnce({
      response: { status: 422, data: { error: 'ineligible_team_queue' } },
    });
    const wrapper = mountPanel();
    await flushPromises();
    await selectAndReview(wrapper);
    await wrapper.get('[data-team-queues-save]').trigger('click');
    await flushPromises();
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER_TEAMS.INELIGIBLE');
    expect(wrapper.get('[data-team-queues-save]').element.disabled).toBe(true);
  });

  it.each([401, 403, 404])(
    'clears private names and selection after denied access %s',
    async status => {
      API.show.mockResolvedValue(
        state([queue('20', { name: 'SYNTHETIC private queue' })])
      );
      const wrapper = mountPanel();
      await flushPromises();
      API.candidates.mockRejectedValueOnce({ response: { status } });
      await wrapper.get('[data-team-queues-search]').trigger('click');
      await flushPromises();
      expect(wrapper.text()).not.toContain('SYNTHETIC private queue');
      expect(wrapper.findAll('[data-team-queue-selected]')).toHaveLength(0);
      expect(wrapper.emitted('denied')).toHaveLength(1);
    }
  );

  it('discards a response started before an authenticated actor change', async () => {
    let resolve;
    API.show.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = mountPanel();
    mocks.user.value = {
      id: 9,
      accounts: [{ id: 1, role: 'agent', permissions: [] }],
    };
    await flushPromises();
    resolve(state([queue('20', { name: 'SYNTHETIC private queue' })]));
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC private queue');
    expect(API.candidates).not.toHaveBeenCalled();
  });

  it('serializes saves so repeated clicks do not issue concurrent replacements', async () => {
    let resolve;
    API.update.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = mountPanel();
    await flushPromises();
    await selectAndReview(wrapper);
    await wrapper.get('[data-team-queues-save]').trigger('click');
    await wrapper.get('[data-team-queues-save]').trigger('click');
    expect(API.update).toHaveBeenCalledTimes(1);
    expect(wrapper.get('[data-team-queues-review]').element.disabled).toBe(
      true
    );
    resolve(state([queue('20')], 'saved'));
    await flushPromises();
    expect(wrapper.emitted('busy')).toEqual([[true], [false]]);
  });
});
