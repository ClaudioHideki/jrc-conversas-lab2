import { flushPromises, shallowMount } from '@vue/test-utils';
import { reactive } from 'vue';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import AutomaticSurveySettings from '../surveys/AutomaticSurveySettings.vue';
import SatisfactionDashboard from '../components/SatisfactionDashboard.vue';

const mocks = vi.hoisted(() => ({
  session: null,
  api: {
    automaticSettings: vi.fn(),
    saveAutomatic: vi.fn(),
    report: vi.fn(),
  },
}));
vi.mock('dashboard/api/serviceDeskSatisfaction', () => ({
  default: mocks.api,
}));
vi.mock('../composables/useServiceDesk', () => ({
  useServiceDesk: () => mocks.session,
}));
vi.mock('../../jrcCustomers/useCustomerMaster', () => ({
  useCustomerMaster: () => ({ canAccess: false }),
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key, locale: { value: 'pt-BR' } }),
}));

const envelope = { account_id: '1', unit_id: '10', contract_version: 1 };
const config = {
  ...envelope,
  enabled: false,
  automation_enabled: true,
  version: 0,
  definition_id: '2',
  channel: 'email',
  inbox_ids: { email: '13' },
  models: [{ id: '2', kind: 'csat', name: 'CSAT' }],
  inboxes: [{ id: '13', name: 'Relacionamento', channel: 'email' }],
};

beforeEach(() => {
  vi.clearAllMocks();
  mocks.session = {
    state: reactive({
      status: 'ready',
      context: {
        account_id: '1',
        user_id: '3',
        units: [{ id: '10' }],
        capabilities: { surveys: { index: true, configure: true } },
      },
    }),
  };
  mocks.api.automaticSettings.mockResolvedValue(config);
  mocks.api.saveAutomatic.mockResolvedValue({
    ...config,
    enabled: true,
    version: 1,
  });
  mocks.api.report.mockResolvedValue({
    ...envelope,
    timezone: 'UTC',
    items: [],
    services: [],
    distribution: [],
    meta: { page: 1, per_page: 25, total: 0 },
    summary: {
      response_count: 0,
      csat: null,
      nps: null,
      trend: [],
      delivery: {
        available: true,
        sent_count: 0,
        delivered_count: 0,
        eligible_count: 1,
        eligible_answered_count: 0,
      },
    },
  });
});

describe('Service Desk automatic surveys', () => {
  it('loads and publishes only the simple settings for the authorized unit', async () => {
    const wrapper = shallowMount(AutomaticSurveySettings, {
      props: { unitId: '10' },
    });
    await flushPromises();
    expect(mocks.api.automaticSettings).toHaveBeenCalledWith(
      '1',
      '10',
      expect.any(AbortSignal)
    );
    expect(wrapper.text()).not.toMatch(/executor|frequência|validade/i);
    await wrapper.get('input[type=checkbox]').setValue(true);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(mocks.api.saveAutomatic).toHaveBeenCalledWith(
      '1',
      '10',
      {
        enabled: true,
        definition_id: '2',
        channel: 'email',
        inbox_ids: { email: '13' },
        version: 1,
      },
      expect.any(AbortSignal)
    );
    expect(wrapper.text()).toContain('JRC_SERVICE_DESK.AUTOMATIC_SURVEY.saved');
    wrapper.unmount();
  });

  it('discards settings when authorization is revoked before the request finishes', async () => {
    let resolve;
    mocks.api.automaticSettings.mockReturnValueOnce(
      new Promise(next => {
        resolve = next;
      })
    );
    const wrapper = shallowMount(AutomaticSurveySettings, {
      props: { unitId: '10' },
    });
    mocks.session.state.context.capabilities.surveys.configure = false;
    resolve(config);
    await flushPromises();
    expect(wrapper.find('form').exists()).toBe(false);
    expect(mocks.api.saveAutomatic).not.toHaveBeenCalled();
    wrapper.unmount();
  });

  it('requests the report on entry without requiring a filter submission', async () => {
    const wrapper = shallowMount(SatisfactionDashboard, {
      props: { unitId: '10' },
    });
    await flushPromises();
    expect(mocks.api.report).toHaveBeenCalledWith(
      '1',
      { unit_id: '10', period_basis: 'cohort', page: 1 },
      expect.any(AbortSignal)
    );
    expect(wrapper.text()).toContain('Aguardando resposta');
    wrapper.unmount();
  });
});
