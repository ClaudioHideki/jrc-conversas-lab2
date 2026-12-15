import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import ConfigurationReviewPreparation from '../ConfigurationReviewPreparation.vue';

const state = vi.hoisted(() => ({ user: null }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    configurationAudits: vi.fn(),
    configurationReview: vi.fn(),
    prepareConfigurationReview: vi.fn(),
  },
}));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => state.user,
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
enableAutoUnmount(afterEach);
const audit = () => ({
  data: { account_id: '1', items: [{ id: 29, audit_sha256: 'a'.repeat(64) }] },
});
const preview = () => ({
  data: {
    account_id: '1',
    item: {
      native_resource_type: 'JrcContactCenter::Unit',
      resource_id: 4,
      audit_event_id: 29,
      audit_sha256: 'a'.repeat(64),
      expected_context: 'b'.repeat(64),
      source_name: 'SYNTHETIC reviewed unit',
      unit_name: 'SYNTHETIC authorized unit',
      provider_applied: false,
      impact: {
        queues: 1,
        configured_memberships: 0,
        team_queue_links: 0,
        local_ivrs_in_unit: 0,
        provider_state: 'not_verified',
        provider_applied: false,
      },
      comparison: [{ name: 'SYNTHETIC before' }, { name: 'SYNTHETIC after' }],
    },
  },
});
const accepted = () => ({
  data: {
    account_id: '1',
    item: {
      review_audit_id: 30,
      replayed: false,
      current: true,
      provider_applied: false,
    },
  },
});
const create = () =>
  mount(ConfigurationReviewPreparation, {
    props: {
      accountId: 1,
      memberId: 3,
      resourceId: 4,
      resourceKey: 'contact_center.unit_configuration',
      authority: 'SYNTHETIC scope A',
    },
  });
const open = async wrapper => {
  await wrapper.get('[data-configuration-review-load]').trigger('click');
  await flushPromises();
};
const confirm = async wrapper => {
  await wrapper
    .get('[data-configuration-review-reason]')
    .setValue('SYNTHETIC explicit local need');
  await wrapper.get('[data-configuration-review-confirm]').setValue(true);
};
const save = async wrapper => {
  await wrapper.get('[data-configuration-review-save]').trigger('click');
  await flushPromises();
};
beforeEach(() => {
  vi.clearAllMocks();
  state.user = ref({
    id: 4,
    accounts: [
      {
        id: 1,
        role: 'agent',
        permissions: [
          'jrc_contact_center_configure',
          'jrc_contact_center_audit',
        ],
      },
    ],
  });
  API.configurationAudits.mockResolvedValue(audit());
  API.configurationReview.mockResolvedValue(preview());
  API.prepareConfigurationReview.mockResolvedValue(accepted());
});

describe('explicit native preparation before requesting configuration approval', () => {
  it('performs no automatic write and requires both reason and explicit local-impact confirmation', async () => {
    const wrapper = create();
    expect(API.configurationAudits).not.toHaveBeenCalled();
    expect(API.prepareConfigurationReview).not.toHaveBeenCalled();
    await open(wrapper);
    expect(wrapper.text()).toContain('SYNTHETIC before');
    expect(wrapper.text()).toContain('SYNTHETIC after');
    expect(
      wrapper.get('[data-configuration-review-save]').attributes('disabled')
    ).toBeDefined();
    await wrapper.get('[data-configuration-review-confirm]').setValue(true);
    expect(
      wrapper.get('[data-configuration-review-save]').attributes('disabled')
    ).toBeDefined();
    await confirm(wrapper);
    await save(wrapper);
    expect(API.prepareConfigurationReview).toHaveBeenCalledTimes(1);
    expect(API.prepareConfigurationReview).toHaveBeenCalledWith(
      1,
      29,
      {
        expected_context: 'b'.repeat(64),
        impact_confirmed: true,
        justification: 'SYNTHETIC explicit local need',
        request_key: expect.any(String),
      },
      { signal: expect.any(AbortSignal) }
    );
    expect(wrapper.emitted('ready').at(-1)[0]).toMatchObject({
      ready: true,
      reviewId: 30,
      accountId: 1,
      memberId: 3,
      resourceId: 4,
    });
  });

  it('reuses the same durable nonce after an uncertain network outcome', async () => {
    API.prepareConfigurationReview.mockRejectedValueOnce(
      new Error('SYNTHETIC unavailable transport')
    );
    const wrapper = create();
    await open(wrapper);
    await confirm(wrapper);
    await save(wrapper);
    const first = API.prepareConfigurationReview.mock.calls[0][2];
    expect(
      wrapper.get('[data-configuration-review-reason]').element.value
    ).toBe(first.justification);
    expect(wrapper.find('[data-configuration-review-ready]').exists()).toBe(
      false
    );
    await save(wrapper);
    expect(API.prepareConfigurationReview.mock.calls[1][2]).toEqual(first);
    expect(wrapper.get('[data-configuration-review-ready]').exists()).toBe(
      true
    );
  });

  it('ignores an old audit list response after switching the selected source', async () => {
    let complete;
    API.configurationAudits.mockReturnValueOnce(
      new Promise(resolve => {
        complete = resolve;
      })
    );
    const wrapper = create();
    await wrapper.get('[data-configuration-review-load]').trigger('click');
    await wrapper.setProps({ resourceId: 5 });
    complete(audit());
    await flushPromises();
    expect(API.configurationReview).not.toHaveBeenCalled();
    expect(wrapper.text()).not.toContain('SYNTHETIC before');
    expect(API.prepareConfigurationReview).not.toHaveBeenCalled();
  });

  it('withdraws the comparison, reason and readiness after a profile switch', async () => {
    const wrapper = create();
    await open(wrapper);
    await confirm(wrapper);
    await save(wrapper);
    state.user.value.accounts[0].permissions = [];
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC before');
    expect(wrapper.find('[data-configuration-review-reason]').exists()).toBe(
      false
    );
    expect(wrapper.emitted('ready').at(-1)[0].ready).toBe(false);
  });

  it('ignores late save success after an authority or account context change', async () => {
    let complete;
    API.prepareConfigurationReview.mockReturnValueOnce(
      new Promise(resolve => {
        complete = resolve;
      })
    );
    const wrapper = create();
    await open(wrapper);
    await confirm(wrapper);
    await wrapper.get('[data-configuration-review-save]').trigger('click');
    const signal = API.prepareConfigurationReview.mock.calls[0][3].signal;
    await wrapper.setProps({ authority: 'SYNTHETIC revoked scope' });
    expect(signal.aborted).toBe(true);
    complete(accepted());
    await flushPromises();
    expect(wrapper.emitted('ready').some(([event]) => event.ready)).toBe(false);
    expect(wrapper.text()).not.toContain('SYNTHETIC before');
  });

  it('refuses a preview whose physical audit digest differs from the authorized source', async () => {
    const wrong = preview();
    wrong.data.item.audit_sha256 = 'c'.repeat(64);
    API.configurationReview.mockResolvedValue(wrong);
    const wrapper = create();
    await open(wrapper);
    expect(wrapper.get('[role="alert"]').exists()).toBe(true);
    expect(wrapper.text()).not.toContain('SYNTHETIC after');
    expect(API.prepareConfigurationReview).not.toHaveBeenCalled();
  });

  it('does not arm approval when the durable replay is no longer current', async () => {
    const old = accepted();
    old.data.item.current = false;
    old.data.item.replayed = true;
    API.prepareConfigurationReview.mockResolvedValue(old);
    const wrapper = create();
    await open(wrapper);
    await confirm(wrapper);
    await save(wrapper);
    expect(wrapper.get('[role="alert"]').text()).toContain('stale');
    expect(wrapper.find('[data-configuration-review-ready]').exists()).toBe(
      false
    );
    expect(wrapper.emitted('ready').some(([event]) => event.ready)).toBe(false);
  });

  it('clears known audit data when the backend denies the current preparation', async () => {
    API.prepareConfigurationReview.mockRejectedValue({
      response: { status: 403 },
    });
    const wrapper = create();
    await open(wrapper);
    await confirm(wrapper);
    await save(wrapper);
    expect(wrapper.text()).not.toContain('SYNTHETIC before');
    expect(wrapper.find('[data-configuration-review-reason]').exists()).toBe(
      false
    );
    expect(wrapper.emitted('ready').at(-1)[0].ready).toBe(false);
  });
});
