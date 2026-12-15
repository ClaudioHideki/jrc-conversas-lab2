import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import ConfigurationApprovalEvidence from '../ConfigurationApprovalEvidence.vue';

const state = vi.hoisted(() => ({ user: null }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { configurationAudit: vi.fn() },
}));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => state.user,
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
enableAutoUnmount(afterEach);
const source = () => ({
  id: 20,
  lock_version: 0,
  fingerprint: 'f'.repeat(64),
  resource_id: 4,
  resource_type: 'JrcContactCenter::Unit',
  module_key: 'contact_center',
  event_key: 'unit_configuration',
  origin: {
    kind: 'contact_center_configuration',
    audit_event_id: 29,
    audit_sha256: 'a'.repeat(64),
    configuration_revision: 'b'.repeat(64),
    local_only: true,
    provider_confirmed: false,
  },
});
const response = () => ({
  data: {
    account_id: '1',
    item: {
      id: 29,
      resource_id: 4,
      native_resource_type: 'JrcContactCenter::Unit',
      audit_sha256: 'a'.repeat(64),
      result: 'recorded_locally',
      before: { name: 'SYNTHETIC before' },
      after: { name: 'SYNTHETIC after' },
    },
  },
});
const create = (request, overrides = {}) =>
  mount(ConfigurationApprovalEvidence, {
    props: {
      request: request || source(),
      accountId: 1,
      memberId: 3,
      ...overrides,
    },
  });
const open = async wrapper => {
  await wrapper.get('[data-configuration-comparison-load]').trigger('click');
  await flushPromises();
};
beforeEach(() => {
  vi.clearAllMocks();
  state.user = ref({
    id: 4,
    accounts: [
      { id: 1, role: 'agent', permissions: ['jrc_contact_center_audit'] },
    ],
  });
});

describe('native approval comparison with current audit authority', () => {
  it('loads the exact authorized comparison when its native request is selected', async () => {
    API.configurationAudit.mockResolvedValue(response());
    const wrapper = create();
    await flushPromises();
    expect(API.configurationAudit).toHaveBeenCalledTimes(1);
    expect(API.configurationAudit).toHaveBeenCalledWith(1, 29, {
      signal: expect.any(AbortSignal),
    });
    expect(wrapper.text()).toContain('SYNTHETIC before');
    expect(wrapper.text()).toContain('SYNTHETIC after');
    expect(wrapper.find('[role="alert"]').exists()).toBe(false);
    expect(wrapper.props('request').origin.provider_confirmed).toBe(false);
  });

  it('clears prior values when current native audit access is refused', async () => {
    API.configurationAudit.mockResolvedValueOnce(response());
    const wrapper = create();
    await flushPromises();
    API.configurationAudit.mockRejectedValueOnce({ response: { status: 403 } });
    await open(wrapper);
    expect(wrapper.text()).not.toContain('SYNTHETIC before');
    expect(
      wrapper.find('[data-configuration-comparison-values]').exists()
    ).toBe(false);
    expect(wrapper.get('[role="alert"]').text()).toContain('unavailable');
  });

  it('refuses a different audit digest without rendering its content', async () => {
    const foreign = response();
    foreign.data.item.audit_sha256 = 'c'.repeat(64);
    API.configurationAudit.mockResolvedValue(foreign);
    const wrapper = create();
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC after');
    expect(wrapper.get('[role="alert"]').text()).toContain('mismatch');
  });

  it('aborts an old request and ignores its late response after selecting another approval', async () => {
    let completeOld;
    let completeNew;
    API.configurationAudit
      .mockReturnValueOnce(
        new Promise(resolve => {
          completeOld = resolve;
        })
      )
      .mockReturnValueOnce(
        new Promise(resolve => {
          completeNew = resolve;
        })
      );
    const wrapper = create();
    const signal = API.configurationAudit.mock.calls[0][2].signal;
    const next = source();
    next.id = 21;
    next.resource_id = 5;
    next.origin = {
      ...next.origin,
      audit_event_id: 30,
      audit_sha256: 'c'.repeat(64),
    };
    await wrapper.setProps({ request: next });
    expect(signal.aborted).toBe(true);
    completeOld(response());
    await flushPromises();
    expect(
      wrapper.find('[data-configuration-comparison-values]').exists()
    ).toBe(false);
    expect(wrapper.text()).not.toContain('SYNTHETIC after');
    const current = response();
    Object.assign(current.data.item, {
      id: 30,
      resource_id: 5,
      audit_sha256: 'c'.repeat(64),
      before: { name: 'SYNTHETIC current before' },
      after: { name: 'SYNTHETIC current after' },
    });
    completeNew(current);
    await flushPromises();
    expect(wrapper.text()).toContain('SYNTHETIC current after');
  });

  it('withdraws already rendered values after a profile change', async () => {
    API.configurationAudit.mockResolvedValue(response());
    const wrapper = create();
    await flushPromises();
    API.configurationAudit.mockRejectedValueOnce({ response: { status: 403 } });
    state.user.value.accounts[0].permissions = [];
    await flushPromises();
    expect(
      wrapper.find('[data-configuration-comparison-values]').exists()
    ).toBe(false);
    expect(wrapper.text()).not.toContain('SYNTHETIC after');
  });

  it('does not fetch for a foreign account or an invalid origin', async () => {
    const wrapper = create(undefined, { accountId: 2 });
    expect(
      wrapper.get('[data-configuration-comparison-load]').attributes('disabled')
    ).toBeDefined();
    await open(wrapper);
    expect(API.configurationAudit).not.toHaveBeenCalled();
    await wrapper.setProps({
      accountId: 1,
      request: { ...source(), origin: {} },
    });
    await open(wrapper);
    expect(API.configurationAudit).not.toHaveBeenCalled();
  });
  it('shows the actual recorded justification and labels only local configured references', async () => {
    const value = response();
    value.data.item.configuration_review = {
      schema_version: 1,
      prepared_locally: true,
      provider_applied: false,
      base_audit_id: 28,
      actor_member_id: 3,
      justification: 'SYNTHETIC explicit local configuration need',
      impact: {
        queues: 1,
        configured_memberships: 0,
        team_queue_links: 0,
        local_ivrs_in_unit: 0,
        provider_state: 'not_verified',
        provider_applied: false,
      },
    };
    API.configurationAudit.mockResolvedValue(value);
    const wrapper = create();
    await flushPromises();
    const summary = wrapper.get('[data-configuration-review-summary]');
    expect(summary.text()).toContain(
      'SYNTHETIC explicit local configuration need'
    );
    expect(summary.text()).toContain('providerUnknown');
    expect(wrapper.text()).toContain('SYNTHETIC before');
  });
});
