import { mount, flushPromises } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import PabxPublication from './PabxPublication.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { publicationOptions: vi.fn(), pabxPublication: vi.fn() },
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const ready = {
  account_id: 1,
  state: 'ready',
  units: [{ id: 4, name: 'North' }],
};
const context = { account_id: 1, unit_id: 4 };
const choices = {
  hours: [],
  queues: [],
  ivr: [],
  numbers: [],
  extensions: [],
  media: [],
  trunks: [],
  audio: [{ id: 6, external_id: '83', name: 'Greeting', kind: 'aud' }],
};
const render = resource =>
  mount(PabxPublication, { props: { accountId: 1, resource } });
async function choose(resource, history = []) {
  API.publicationOptions
    .mockResolvedValueOnce({ data: ready })
    .mockResolvedValueOnce({
      data: { ...ready, unit_id: 4, choices, history },
    });
  const view = render(resource);
  await view.get('[data-publish-open]').trigger('click');
  await flushPromises();
  await view.get('[data-publish-unit]').setValue('4');
  await flushPromises();
  return view;
}

describe('Explicit PABX publication', () => {
  beforeEach(() => vi.resetAllMocks());

  it.each(['hours', 'numbers', 'audio', 'extensions', 'ivr', 'queues'])(
    'loads %s only for an explicit unit without writing',
    async resource => {
      const view = await choose(resource);
      expect(view.find('[data-source]').exists()).toBe(true);
      expect(API.publicationOptions).toHaveBeenLastCalledWith(
        1,
        resource,
        { unit_id: 4 },
        expect.anything()
      );
      expect(API.pabxPublication).not.toHaveBeenCalled();
      expect(view.find('[data-send]').exists()).toBe(false);
      view.unmount();
    }
  );

  it('requires a review and then explicit consent and sends once', async () => {
    const view = await choose('audio');
    const revision = { revision: 'r', expires: 123 };
    API.pabxPublication
      .mockResolvedValueOnce({
        data: { ...context, ...revision, operation: 'update', state: 'review' },
      })
      .mockResolvedValueOnce({
        data: { ...context, id: 3, state: 'accepted' },
      });
    await view.get('[data-source]').setValue('6');
    await view.get('[data-name]').setValue('Welcome');
    await view.get('form').trigger('submit');
    await flushPromises();
    const body = {
      unit_id: 4,
      draft: { source: 6, kind: 'aud', name: 'Welcome', asset: '' },
    };
    expect(API.pabxPublication).toHaveBeenCalledWith(
      1,
      'audio',
      'review',
      body
    );
    expect(view.get('[data-send]').element.disabled).toBe(true);
    await view.get('[data-publish-consent]').setValue(true);
    const send = view.get('[data-send]');
    await Promise.all([send.trigger('click'), send.trigger('click')]);
    await flushPromises();
    expect(API.pabxPublication).toHaveBeenCalledTimes(2);
    expect(API.pabxPublication).toHaveBeenLastCalledWith(
      1,
      'audio',
      'publish',
      { ...body, ...revision, confirm: true }
    );
    expect(view.get('[role="status"]').text()).toContain('accepted');
    expect(view.find('[data-send]').exists()).toBe(false);
    view.unmount();
  });

  it('discards a late review after changing account', async () => {
    const view = await choose('hours');
    let resolve;
    API.pabxPublication.mockReturnValueOnce(
      new Promise(done => {
        resolve = done;
      })
    );
    await view.get('form').trigger('submit');
    await view.setProps({ accountId: 2 });
    resolve({ data: { ...context, state: 'review', revision: 'r' } });
    await flushPromises();
    expect(view.find('[data-publish-unit]').exists()).toBe(false);
    expect(view.find('[data-send]').exists()).toBe(false);
    view.unmount();
  });

  it('checks a pending receipt without resending it', async () => {
    const view = await choose('queues', [
      { id: 5, at: '2026-12-23', operation: 'update', state: 'uncertain' },
    ]);
    API.pabxPublication.mockResolvedValueOnce({
      data: { ...context, id: 5, state: 'confirmed' },
    });
    await view.get('[data-reconcile]').trigger('click');
    await flushPromises();
    expect(API.pabxPublication).toHaveBeenCalledTimes(1);
    expect(API.pabxPublication).toHaveBeenCalledWith(1, 'queues', 'check', {
      unit_id: 4,
      publication_id: 5,
    });
    expect(view.get('[role="status"]').text()).toContain('confirmed');
    view.unmount();
  });

  it('keeps the form closed when the write contract is disabled', async () => {
    API.publicationOptions.mockResolvedValueOnce({
      data: { account_id: 1, state: 'disabled' },
    });
    const view = render('audio');
    await view.get('[data-publish-open]').trigger('click');
    await flushPromises();
    expect(view.get('[role="alert"]').text()).toContain('DISABLED');
    expect(view.find('form').exists()).toBe(false);
    view.unmount();
  });
});
