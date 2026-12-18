import { afterEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import RecordingCallContext from './RecordingCallContext.vue';

vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key, locale: { value: 'pt_BR' } }),
}));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { call: vi.fn() },
}));
const result = () => ({
  account_id: '1',
  item: {
    id: '7',
    external_session_id: 'SYNTHETIC-recorded-call',
    contact_id: '2',
    queue: { name: 'SYNTHETIC native queue' },
    attendant: { id: '11', name: 'SYNTHETIC source attendant' },
    customer: {
      status: 'identified',
      ambiguous: false,
      contacts: [
        {
          id: '2',
          name: 'SYNTHETIC authorized contact',
          company: { id: '9', name: 'SYNTHETIC covered company' },
        },
      ],
      directory: { contact_id: '2' },
    },
  },
});
const render = (props = {}) =>
  mount(RecordingCallContext, {
    props: {
      accountId: '1',
      callSessionId: '7',
      callId: 'SYNTHETIC-recorded-call',
      operationalContextAllowed: true,
      ...props,
    },
    global: {
      stubs: {
        LinkedContactMaster: true,
        RecordingAnalysis: {
          name: 'RecordingAnalysis',
          props: {
            accountId: { type: [String, Number], required: true },
            recordingId: { type: [String, Number], required: true },
            contextOnly: { type: Boolean, default: false },
          },
          template: '<div data-native-context-analysis-stub />',
        },
        RecordingRelationshipAction: {
          name: 'RecordingRelationshipAction',
          emits: ['changed'],
          template: '<div data-native-relationship-action-stub />',
        },
        RecordingTicketAction: {
          name: 'RecordingTicketAction',
          props: [
            'accountId',
            'recordingId',
            'callSessionId',
            'callId',
            'contactId',
            'enabled',
          ],
          template: '<div data-native-ticket-action-stub />',
        },
        RecordingCustomerLink: {
          name: 'RecordingCustomerLink',
          props: [
            'accountId',
            'recordingId',
            'callSessionId',
            'callId',
            'enabled',
          ],
          emits: ['updated'],
          template: '<div data-native-manual-customer-link-stub />',
        },
        RecordingCustomerRecords: {
          name: 'RecordingCustomerRecords',
          props: [
            'accountId',
            'contactId',
            'callSessionId',
            'callId',
            'enabled',
            'revision',
          ],
          template: '<div data-native-customer-records-host-stub />',
        },
      },
    },
  });
enableAutoUnmount(afterEach);
afterEach(() => vi.resetAllMocks());

describe('current native call context inside recording details', () => {
  it('refreshes only the consulted records after a Relationship receipt without unmounting its success dialog', async () => {
    API.call.mockResolvedValue({ data: result() });
    const wrapper = render({ recordingId: '8' });
    await flushPromises();
    const action = wrapper.getComponent({
      name: 'RecordingRelationshipAction',
    });
    const records = wrapper.getComponent({ name: 'RecordingCustomerRecords' });
    expect(records.props('revision')).toBe(0);
    action.vm.$emit('changed');
    await flushPromises();
    expect(records.props('revision')).toBe(1);
    expect(
      wrapper.getComponent({ name: 'RecordingRelationshipAction' }).vm
    ).toBe(action.vm);
    expect(wrapper.getComponent({ name: 'RecordingCustomerRecords' }).vm).toBe(
      records.vm
    );
    expect(API.call).toHaveBeenCalledTimes(1);
    expect(wrapper.get('[data-recording-context-contact]').text()).toBe(
      'SYNTHETIC authorized contact'
    );
  });

  it('reuses the authenticated existing call API and the native linked-master component', async () => {
    API.call.mockResolvedValue({ data: result() });
    const wrapper = render();
    await flushPromises();
    expect(API.call).toHaveBeenCalledTimes(1);
    expect(API.call).toHaveBeenCalledWith('1', '7');
    expect(wrapper.get('[data-recording-context-agent]').text()).toBe(
      'SYNTHETIC source attendant'
    );
    expect(wrapper.get('[data-recording-context-contact]').text()).toBe(
      'SYNTHETIC authorized contact'
    );
    expect(wrapper.get('[data-recording-context-company]').text()).toBe(
      'SYNTHETIC covered company'
    );
    expect(
      wrapper.getComponent({ name: 'LinkedContactMaster' }).props()
    ).toMatchObject({
      accountId: '1',
      call: result().item,
      customer: result().item.customer,
      enabled: true,
      showHistory: true,
    });
  });

  it('does not infer a customer from a unique phone candidate or transcript text', async () => {
    const data = result();
    data.item.contact_id = null;
    data.item.metadata = { transcript: 'SYNTHETIC untrusted identity' };
    data.item.attendant = null;
    API.call.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC authorized contact');
    expect(wrapper.text()).not.toContain('SYNTHETIC untrusted identity');
    expect(wrapper.get('[data-recording-context-agent]').text()).toContain(
      'UNKNOWN'
    );
    expect(wrapper.get('[data-recording-context-identity]').text()).toContain(
      'UNLINKED'
    );
    expect(
      wrapper.findComponent({ name: 'LinkedContactMaster' }).exists()
    ).toBe(false);
  });

  it('does not choose the first ambiguous candidate or another explicit contact', async () => {
    const data = result();
    data.item.customer.ambiguous = true;
    API.call.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC authorized contact');
    expect(wrapper.get('[data-recording-context-identity]').text()).toContain(
      'AMBIGUOUS'
    );
    const nextResponse = result();
    nextResponse.item.contact_id = '99';
    API.call.mockResolvedValueOnce({ data: nextResponse });
    await wrapper.setProps({ operationalContextAllowed: false });
    await wrapper.setProps({ operationalContextAllowed: true });
    await flushPromises();
    expect(API.call).toHaveBeenCalledTimes(2);
    expect(
      wrapper.findComponent({ name: 'LinkedContactMaster' }).exists()
    ).toBe(false);
    expect(wrapper.get('[data-recording-context-identity]').text()).toContain(
      'UNLINKED'
    );
  });

  it('clears the customer immediately on authority withdrawal without another API read', async () => {
    API.call.mockResolvedValue({ data: result() });
    const wrapper = render();
    await flushPromises();
    await wrapper.setProps({ operationalContextAllowed: false });
    expect(wrapper.text()).not.toContain('SYNTHETIC authorized contact');
    expect(wrapper.find('[data-recording-context-agent]').exists()).toBe(false);
    expect(wrapper.get('[role="alert"]').text()).toContain('RESTRICTED');
    expect(API.call).toHaveBeenCalledTimes(1);
    expect(
      wrapper.findComponent({ name: 'LinkedContactMaster' }).exists()
    ).toBe(false);
  });

  it.each(['account', 'call-session', 'external-call'])(
    'never renders a mismatched %s identity',
    async kind => {
      const data = result();
      if (kind === 'account') data.account_id = '8';
      if (kind === 'call-session') data.item.id = '8';
      if (kind === 'external-call')
        data.item.external_session_id = 'SYNTHETIC-other';
      API.call.mockResolvedValue({ data });
      const wrapper = render();
      await flushPromises();
      expect(wrapper.text()).not.toContain('SYNTHETIC authorized contact');
      expect(wrapper.text()).not.toContain('SYNTHETIC source attendant');
      expect(wrapper.get('[role="alert"]').text()).toContain('ERROR');
    }
  );

  it('ignores a late response after switching accounts and recordings', async () => {
    let resolveFirst;
    API.call.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveFirst = resolve;
        })
    );
    API.call.mockRejectedValueOnce({ response: { status: 404 } });
    const wrapper = render();
    await wrapper.setProps({
      accountId: '2',
      callSessionId: '8',
      callId: 'SYNTHETIC-other',
    });
    await flushPromises();
    resolveFirst({ data: result() });
    await flushPromises();
    expect(API.call).toHaveBeenLastCalledWith('2', '8');
    expect(wrapper.text()).not.toContain('SYNTHETIC authorized contact');
    expect(wrapper.get('[role="alert"]').text()).toContain('RESTRICTED');
  });

  it('keeps a source failure local and supports an explicit fresh authorized retry', async () => {
    API.call.mockRejectedValueOnce({ response: { status: 503 } });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain('ERROR');
    API.call.mockResolvedValueOnce({ data: result() });
    await wrapper.get('[data-recording-context-retry]').trigger('click');
    await flushPromises();
    expect(API.call).toHaveBeenCalledTimes(2);
    expect(wrapper.get('[data-recording-context-contact]').text()).toBe(
      'SYNTHETIC authorized contact'
    );
  });

  it('honors an explicit restricted source and never opens the native directory for it', async () => {
    const data = result();
    data.item.customer.status = 'restricted';
    API.call.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC authorized contact');
    expect(wrapper.get('[data-recording-context-identity]').text()).toContain(
      'RESTRICTED'
    );
    expect(
      wrapper.findComponent({ name: 'LinkedContactMaster' }).exists()
    ).toBe(false);
  });
});

describe('native customer records follow the exact authorized recording contact', () => {
  it('passes the exact original account, call and directory contact to the reused module host', async () => {
    API.call.mockResolvedValue({ data: result() });
    const wrapper = render();
    await flushPromises();
    expect(
      wrapper.getComponent({ name: 'RecordingCustomerRecords' }).props()
    ).toMatchObject({
      accountId: '1',
      contactId: '2',
      callSessionId: '7',
      callId: 'SYNTHETIC-recorded-call',
      enabled: true,
    });
  });

  it('does not open native customer lists when the directory identity differs from the selected call contact', async () => {
    const data = result();
    data.item.customer.directory.contact_id = '99';
    API.call.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    expect(
      wrapper.findComponent({ name: 'RecordingCustomerRecords' }).exists()
    ).toBe(false);
  });
});

it('offers the manual native-master flow for an unlinked call without treating a phone candidate as an established identity', async () => {
  const data = result();
  data.item.contact_id = null;
  data.item.customer.identity_source = 'phone_candidates';
  API.call.mockResolvedValue({ data });
  const wrapper = render({ recordingId: '8' });
  await flushPromises();
  expect(
    wrapper.getComponent({ name: 'RecordingCustomerLink' }).props()
  ).toMatchObject({
    accountId: '1',
    recordingId: '8',
    callSessionId: '7',
    callId: data.item.external_session_id,
    enabled: true,
  });
  expect(wrapper.findComponent({ name: 'LinkedContactMaster' }).exists()).toBe(
    false
  );
  expect(wrapper.text()).not.toContain('SYNTHETIC authorized contact');
  wrapper.getComponent({ name: 'RecordingCustomerLink' }).vm.$emit('updated');
  await flushPromises();
  expect(API.call).toHaveBeenCalledTimes(2);
});
it('never offers the manual flow as a replacement for an existing explicit call contact', async () => {
  API.call.mockResolvedValue({ data: result() });
  const wrapper = render({ recordingId: '8' });
  await flushPromises();
  expect(
    wrapper.findComponent({ name: 'RecordingCustomerLink' }).exists()
  ).toBe(false);
  expect(
    wrapper.getComponent({ name: 'RecordingTicketAction' }).props()
  ).toMatchObject({
    accountId: '1',
    recordingId: '8',
    callSessionId: '7',
    callId: result().item.external_session_id,
    contactId: '2',
    enabled: true,
  });
});

describe('authorized source update metadata without fabricated dates', () => {
  const current = () => {
    const data = result();
    data.item.customer.identity_source = 'call_contact_link';
    data.item.customer.contacts[0].updated_at = '2026-12-01T12:34:56Z';
    data.item.customer.contacts[0].company.updated_at = '2026-11-30T20:10:00Z';
    data.item.customer.contacts[0].company.active = false;
    return data;
  };
  it('shows only native source timestamps, confirmed link and the actual company state', async () => {
    API.call.mockResolvedValue({ data: current() });
    const wrapper = render();
    await flushPromises();
    expect(
      wrapper
        .get('[data-recording-context-contact-updated]')
        .attributes('datetime')
    ).toBe('2026-12-01T12:34:56Z');
    expect(wrapper.get('[data-recording-context-contact-updated]').text()).toBe(
      '2026-12-01T12:34:56Z'
    );
    expect(
      wrapper
        .get('[data-recording-context-company-updated]')
        .attributes('datetime')
    ).toBe('2026-11-30T20:10:00Z');
    expect(
      wrapper.get('[data-recording-context-contact-origin]').text()
    ).toContain('CONFIRMED_LINK');
    expect(
      wrapper.get('[data-recording-context-company-origin]').text()
    ).toContain('COMPANY_INACTIVE');
    expect(API.call).toHaveBeenCalledTimes(1);
  });
  it('uses the explicitly supplied native account zone and preserves the exact ISO source', async () => {
    API.call.mockResolvedValue({ data: current() });
    const wrapper = render({ timezone: 'America/Sao_Paulo' });
    await flushPromises();
    expect(
      wrapper
        .get('[data-recording-context-contact-updated]')
        .attributes('datetime')
    ).toBe('2026-12-01T12:34:56Z');
    expect(
      wrapper.get('[data-recording-context-contact-updated]').text()
    ).toContain('09:34');
    await wrapper.setProps({ timezone: 'SYNTHETIC/Unknown' });
    expect(wrapper.get('[data-recording-context-contact-updated]').text()).toBe(
      '2026-12-01T12:34:56Z'
    );
  });
  it('does not replace missing or malformed dates and company state with a current time or active label', async () => {
    const data = current();
    data.item.customer.contacts[0].updated_at = 'SYNTHETIC invalid timestamp';
    delete data.item.customer.contacts[0].company.updated_at;
    delete data.item.customer.contacts[0].company.active;
    API.call.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    expect(
      wrapper.find('[data-recording-context-contact-updated]').exists()
    ).toBe(false);
    expect(
      wrapper.find('[data-recording-context-company-updated]').exists()
    ).toBe(false);
    expect(
      wrapper.get('[data-recording-context-company-origin]').text()
    ).toContain('UNKNOWN');
    expect(wrapper.text()).not.toContain('SYNTHETIC invalid timestamp');
    expect(wrapper.text()).not.toContain('COMPANY_ACTIVE');
  });
  it('withdraws source metadata with the current authority and does not disclose telephone candidate metadata', async () => {
    API.call.mockResolvedValueOnce({ data: current() });
    const wrapper = render();
    await flushPromises();
    await wrapper.setProps({ operationalContextAllowed: false });
    expect(
      wrapper.find('[data-recording-context-contact-origin]').exists()
    ).toBe(false);
    expect(wrapper.text()).not.toContain('2026-12-01');
    const candidate = current();
    candidate.item.contact_id = null;
    candidate.item.customer.identity_source = 'phone_candidates';
    API.call.mockResolvedValueOnce({ data: candidate });
    await wrapper.setProps({ operationalContextAllowed: true });
    await flushPromises();
    expect(
      wrapper.find('[data-recording-context-contact-origin]').exists()
    ).toBe(false);
    expect(
      wrapper.find('[data-recording-context-company-origin]').exists()
    ).toBe(false);
    expect(wrapper.text()).not.toContain('2026-11-30');
  });
  it('never assigns a source state or timestamp to an absent company', async () => {
    const data = current();
    data.item.customer.contacts[0].company = null;
    API.call.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    expect(
      wrapper.find('[data-recording-context-company-origin]').exists()
    ).toBe(false);
    expect(
      wrapper.find('[data-recording-context-contact-updated]').exists()
    ).toBe(true);
  });
});

describe('native overview criteria disclosure', () => {
  it('explains native scope, period and status criteria without another API or recalculating metrics', async () => {
    API.call.mockResolvedValue({ data: result() });
    const wrapper = render();
    await flushPromises();
    const criteria = wrapper.get('[data-recording-context-indicator-criteria]');
    expect(criteria.text()).toContain('INDICATOR_WINDOW');
    expect(criteria.text()).toContain('INDICATOR_AUTHORITY');
    expect(criteria.text()).toContain('INDICATOR_CRM');
    expect(criteria.text()).toContain('INDICATOR_VALUES');
    expect(criteria.text()).toContain('INDICATOR_RENEWAL');
    expect(criteria.text()).toContain('INDICATOR_SD');
    expect(criteria.text()).toContain('INDICATOR_PROJECTS');
    expect(API.call).toHaveBeenCalledTimes(1);
  });
  it('keeps criteria attached only to the exact available native directory identity', async () => {
    const data = result();
    data.item.customer.directory.contact_id = '99';
    API.call.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    expect(
      wrapper.find('[data-recording-context-indicator-criteria]').exists()
    ).toBe(false);
  });
});

describe('native authorized unit source metadata', () => {
  it('shows the exact authorized operational unit source timestamp and inactive status', async () => {
    const data = result();
    data.item.current_unit_id = '80';
    data.item.customer.unit = {
      id: '80',
      name: 'SYNTHETIC native authorized unit',
      status: 'inactive',
      updated_at: '2026-12-03T12:34:56Z',
    };
    API.call.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    const source = wrapper.get('[data-recording-context-unit-origin]');
    expect(source.text()).toContain('UNIT_ORIGIN');
    expect(source.text()).toContain('UNIT_INACTIVE');
    expect(wrapper.get('[data-recording-context-unit]').text()).toBe(
      'SYNTHETIC native authorized unit'
    );
    expect(
      wrapper
        .get('[data-recording-context-unit-updated]')
        .attributes('datetime')
    ).toBe(data.item.customer.unit.updated_at);
    expect(API.call).toHaveBeenCalledTimes(1);
  });
  it.each(['mismatched native unit', 'missing directory authority'])(
    'does not expose unit metadata for %s',
    async condition => {
      const data = result();
      data.item.current_unit_id = '80';
      data.item.customer.unit = {
        id: '80',
        name: 'SYNTHETIC unit which must stay hidden',
        status: 'active',
        updated_at: '2026-12-03T12:34:56Z',
      };
      if (condition === 'mismatched native unit')
        data.item.customer.unit.id = '81';
      else data.item.customer.directory = null;
      API.call.mockResolvedValue({ data });
      const wrapper = render();
      await flushPromises();
      expect(
        wrapper.find('[data-recording-context-unit-origin]').exists()
      ).toBe(false);
      expect(wrapper.text()).not.toContain(
        'SYNTHETIC unit which must stay hidden'
      );
      expect(wrapper.text()).not.toContain('2026-12-03T12:34:56Z');
    }
  );
});

describe('independent readonly Nico context composition', () => {
  it('does not grant native customer data when a listener may read the compact analysis', async () => {
    API.call.mockResolvedValue({ data: result() });
    const wrapper = render({
      recordingId: '15',
      operationalContextAllowed: false,
      analysisContextAllowed: true,
    });
    await flushPromises();
    expect(
      wrapper.getComponent({ name: 'RecordingAnalysis' }).props()
    ).toMatchObject({
      accountId: '1',
      recordingId: '15',
      contextOnly: true,
    });
    expect(API.call).not.toHaveBeenCalled();
    expect(wrapper.find('[data-recording-context-contact]').exists()).toBe(
      false
    );
    expect(
      wrapper.findComponent({ name: 'LinkedContactMaster' }).exists()
    ).toBe(false);
    expect(wrapper.text()).toContain('RESTRICTED');
  });
  it('withdraws the Nico presentation independently without resetting the still-authorized native customer or its master', async () => {
    API.call.mockResolvedValue({ data: result() });
    const wrapper = render({ recordingId: '15', analysisContextAllowed: true });
    await flushPromises();
    const master = wrapper.getComponent({ name: 'LinkedContactMaster' });
    expect(wrapper.findComponent({ name: 'RecordingAnalysis' }).exists()).toBe(
      true
    );
    await wrapper.setProps({ analysisContextAllowed: false });
    expect(wrapper.findComponent({ name: 'RecordingAnalysis' }).exists()).toBe(
      false
    );
    expect(wrapper.get('[data-recording-context-contact]').text()).toBe(
      'SYNTHETIC authorized contact'
    );
    expect(wrapper.getComponent({ name: 'LinkedContactMaster' }).vm).toBe(
      master.vm
    );
    expect(API.call).toHaveBeenCalledTimes(1);
  });
});
