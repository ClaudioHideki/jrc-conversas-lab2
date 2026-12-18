import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import InboxVoicePanel from './InboxVoicePanel.vue';
import InboxChannelGroups from './InboxChannelGroups.vue';
import CallExperiencePage from '../jrcContactCenter/views/visual/CallExperiencePage.vue';
import CallWorkspace from '../jrcContactCenter/views/CallWorkspace.vue';
import { openEmbeddedSoftphone } from '../webphone/useEmbeddedSoftphone';
import API from 'dashboard/api/jrcContactCenter';
import { clearVoiceNoteDrafts, writeVoiceNoteDraft } from './voiceNoteDrafts';

const state = vi.hoisted(() => ({
  sip: null,
  calls: {},
  initiating: null,
  route: null,
}));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => ref({ id: 3, accounts: [{ id: 1, role: 'agent' }] }),
}));
vi.mock('vue-router', () => ({ useRoute: () => state.route }));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key, locale: ref('pt_BR') }),
}));
vi.mock('dashboard/stores/calls', () => ({ useCallsStore: () => state.calls }));
vi.mock('dashboard/composables/useWhatsappCallSession', () => ({
  useWhatsappCallSession: () => ({ isInitiating: state.initiating }),
}));
vi.mock('../webphone/useSipWebphone', () => ({
  useSipWebphone: () => state.sip,
}));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { saveCallObservations: vi.fn(), call: vi.fn(), context: vi.fn() },
}));
enableAutoUnmount(afterEach);
const props = {
  accountId: 1,
  allowed: true,
  sessionView: true,
  capabilities: {
    sip_webrtc: 'available',
    hold: 'available',
    transfer_blind: 'available',
    transfer_attended: 'available',
  },
};
const record = {
  id: 7,
  provider: 'jrc_pabx',
  external_session_id: 'native-7',
  status: 'connected',
  direction: 'inbound',
  ani: '1410',
  dnis: '1411',
  lock_version: 3,
  started_at: '2026-10-23T12:00:00Z',
  answered_at: '2026-10-23T12:00:00Z',
  metadata: { attendance_observations: { text: 'Texto salvo' } },
  queue: { name: 'Fila sintética' },
  attendant: { name: 'Agente sintético' },
};
const selected = {
  ...props,
  sessionView: false,
  nativeCallId: 7,
  callRecord: record,
  customer: { name: 'Cliente sintético' },
};
const button = (wrapper, key) => wrapper.get(`[data-voice-action="${key}"]`);
beforeEach(() => {
  clearVoiceNoteDrafts();
  state.sip = Object.fromEntries(
    Object.entries({
      accountId: 1,
      callId: 'native-7',
      incoming: false,
      hasCall: false,
      established: false,
      held: false,
      muted: false,
      holdPending: false,
      transferring: false,
      errorMessage: '',
      credential: { extension: '1410' },
      remoteNumber: '1410',
      duration: '03:27',
      destination: '',
      sessionState: '',
      configured: true,
      registered: true,
      extensionEnabled: true,
      connecting: false,
    }).map(([key, value]) => [key, ref(value)])
  );
  [
    'call',
    'answer',
    'reject',
    'hangup',
    'setMuted',
    'setHold',
    'pressKey',
    'turnOnExtension',
    'turnOffExtension',
  ].forEach(key => {
    state.sip[key] = vi.fn();
  });
  state.sip.transferCall = vi.fn().mockResolvedValue(true);
  state.calls = { hasActiveCall: false, hasIncomingCall: false };
  state.initiating = ref(false);
  vi.clearAllMocks();
});
describe('contact center call page', () => {
  beforeEach(() => {
    state.route = { params: { accountId: '1' }, query: {} };
    API.context.mockResolvedValue({
      data: { capabilities: { operate: true } },
    });
  });

  it('pauses and ends the active SIP call through the shared softphone', async () => {
    state.sip.hasCall.value = true;
    state.sip.established.value = true;
    state.sip.hangup.mockImplementation(async () => {
      state.sip.hasCall.value = false;
    });
    const wrapper = mount(CallExperiencePage);
    await flushPromises();

    await button(wrapper, 'HOLD').trigger('click');
    expect(state.sip.setHold).toHaveBeenCalledWith(true);
    const hangup = wrapper
      .findAll('button')
      .find(item => item.text() === 'VOICE_V4.HANGUP');
    await hangup.trigger('click');
    await flushPromises();
    expect(state.sip.hangup).toHaveBeenCalledOnce();
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.CALL.NO_BROWSER_CALL');
    expect(wrapper.findComponent(InboxVoicePanel).exists()).toBe(false);
  });

  it('only shows SIP controls for the exact selected record in the same account', async () => {
    state.route.params.callId = '7';
    state.sip.hasCall.value = true;
    state.sip.established.value = true;
    const wrapper = mount(CallExperiencePage, {
      global: { stubs: { CallWorkspace: true } },
    });
    await flushPromises();
    const workspace = wrapper.getComponent(CallWorkspace);
    workspace.vm.$emit('loaded', { call: record });
    await flushPromises();
    expect(wrapper.findComponent(InboxVoicePanel).exists()).toBe(false);
    workspace.vm.$emit('loaded', { call: { ...record, provider: 'sip' } });
    await flushPromises();
    expect(wrapper.findComponent(InboxVoicePanel).exists()).toBe(true);
    state.sip.accountId.value = 2;
    await flushPromises();
    expect(wrapper.findComponent(InboxVoicePanel).exists()).toBe(false);
    expect(state.sip.hangup).not.toHaveBeenCalled();
  });
});
describe('central shared voice panel', () => {
  it('opens the global DTMF keypad as a labeled overlay and closes it with Escape without ending the call', async () => {
    state.sip.hasCall.value = true;
    state.sip.established.value = true;
    const wrapper = mount(InboxVoicePanel, {
      props: { ...props, controlsOnly: true },
    });
    expect(wrapper.find('[data-call-keypad]').exists()).toBe(false);
    await button(wrapper, 'KEYPAD').trigger('click');
    const keypad = wrapper.get('[data-call-keypad]');
    expect(keypad.attributes('role')).toBe('group');
    expect(keypad.attributes('aria-label')).toBe('SOFTPHONE.CENTRAL.KEYPAD');
    expect(keypad.classes()).toContain('absolute');
    await keypad.findAll('button')[0].trigger('click');
    expect(state.sip.pressKey).toHaveBeenCalledWith('1');
    window.dispatchEvent(
      new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })
    );
    await flushPromises();
    expect(wrapper.find('[data-call-keypad]').exists()).toBe(false);
    expect(state.sip.hangup).not.toHaveBeenCalled();
  });

  it('can hang up once while a hold request is still awaiting a response', async () => {
    state.sip.hasCall.value = true;
    state.sip.established.value = true;
    let resolveHold;
    let resolveHangup;
    state.sip.setHold.mockImplementation(
      () =>
        new Promise(done => {
          resolveHold = done;
        })
    );
    state.sip.hangup.mockImplementation(
      () =>
        new Promise(done => {
          resolveHangup = done;
        })
    );
    const wrapper = mount(InboxVoicePanel, {
      props: { ...props, controlsOnly: true },
    });
    await button(wrapper, 'HOLD').trigger('click');
    wrapper.vm.endCall();
    wrapper.vm.endCall();
    expect(state.sip.hangup).toHaveBeenCalledOnce();
    resolveHangup();
    resolveHold();
    await flushPromises();
  });
  it('renders a controls-only global surface without a second dialer or notes form', () => {
    state.sip.hasCall.value = true;
    const wrapper = mount(InboxVoicePanel, {
      props: { ...props, controlsOnly: true },
    });
    expect(wrapper.find('[data-voice-controls]').exists()).toBe(true);
    expect(wrapper.find('[data-call-observations]').exists()).toBe(false);
    expect(wrapper.find('[data-central-dialer]').exists()).toBe(false);
  });

  it('keeps note editing while the global shell owns all telephone controls', () => {
    state.sip.hasCall.value = true;
    const wrapper = mount(InboxVoicePanel, {
      props: { ...selected, showControls: false },
    });
    expect(wrapper.find('[data-call-observations] textarea').exists()).toBe(
      true
    );
    expect(wrapper.find('[data-voice-controls]').exists()).toBe(false);
  });

  it('marks confirmed mute and hold as persistent pressed states', () => {
    state.sip.hasCall.value = true;
    state.sip.established.value = true;
    state.sip.muted.value = true;
    state.sip.held.value = true;
    const wrapper = mount(InboxVoicePanel, { props: selected });
    expect(button(wrapper, 'MUTE').attributes('aria-pressed')).toBe('true');
    expect(button(wrapper, 'HOLD').attributes('aria-pressed')).toBe('true');
  });
  it('accepts call shortcuts outside editors but never captures typing or ends a call with Escape', async () => {
    state.sip.hasCall.value = true;
    state.sip.established.value = true;
    const wrapper = mount(InboxVoicePanel, {
      props: { ...props, controlsOnly: true },
      attachTo: document.body,
    });
    document.body.dispatchEvent(
      new KeyboardEvent('keydown', { key: 'm', bubbles: true })
    );
    await flushPromises();
    expect(state.sip.setMuted).toHaveBeenCalledOnce();
    const editor = document.createElement('textarea');
    document.body.appendChild(editor);
    editor.dispatchEvent(
      new KeyboardEvent('keydown', { key: 'm', bubbles: true })
    );
    document.body.dispatchEvent(
      new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })
    );
    await flushPromises();
    expect(state.sip.setMuted).toHaveBeenCalledOnce();
    expect(state.sip.hangup).not.toHaveBeenCalled();
    editor.remove();
    wrapper.unmount();
  });

  it('preserves an unsaved draft across internal remount for the same user and attendance', async () => {
    const draftProps = { ...selected, draftUserId: 91 };
    const first = mount(InboxVoicePanel, { props: draftProps });
    await first.get('textarea').setValue('Rascunho ainda não salvo');
    first.unmount();
    const reopened = mount(InboxVoicePanel, { props: draftProps });
    expect(reopened.get('textarea').element.value).toBe(
      'Rascunho ainda não salvo'
    );
    const otherUser = mount(InboxVoicePanel, {
      props: { ...draftProps, draftUserId: 92 },
    });
    expect(otherUser.get('textarea').element.value).toBe('Texto salvo');
  });

  it('accepts a late linked outbound draft without requiring a remount or overwriting user edits', async () => {
    const wrapper = mount(InboxVoicePanel, {
      props: { ...selected, draftUserId: 91 },
    });
    writeVoiceNoteDraft(1, 91, 7, {
      text: 'Motivo da ligação: Retorno',
      baseline: 'Texto salvo',
      version: 3,
    });
    await flushPromises();
    expect(wrapper.get('textarea').element.value).toBe(
      'Motivo da ligação: Retorno'
    );
    await wrapper.get('textarea').setValue('Minha edição em andamento');
    writeVoiceNoteDraft(1, 91, 7, {
      text: 'Resposta atrasada',
      baseline: 'Texto salvo',
      version: 3,
    });
    await flushPromises();
    expect(wrapper.get('textarea').element.value).toBe(
      'Minha edição em andamento'
    );
  });

  it('opens the central dialer and prefills a customer number without placing a call', async () => {
    const wrapper = mount(InboxVoicePanel, { props, attachTo: document.body });
    expect(openEmbeddedSoftphone(1, '+55 (11) 98765-0000')).toBe(true);
    await flushPromises();
    expect(wrapper.emitted('open')).toHaveLength(1);
    expect(wrapper.get('[data-central-dialer] input').element.value).toBe(
      '11987650000'
    );
    expect(document.activeElement).toBe(wrapper.get('input[type=tel]').element);
    expect(state.sip.call).not.toHaveBeenCalled();
    await wrapper.get('[data-central-dialer]').trigger('submit');
    expect(state.sip.call).toHaveBeenCalledOnce();
    expect(openEmbeddedSoftphone(2)).toBe(false);
  });
  it('releases ownership when authorization or Account changes and never creates a SIP client', async () => {
    const wrapper = mount(InboxVoicePanel, { props });
    await wrapper.setProps({ accountId: 2 });
    expect(openEmbeddedSoftphone(1)).toBe(false);
    expect(openEmbeddedSoftphone(2)).toBe(false);
    state.sip.accountId.value = 2;
    await flushPromises();
    expect(openEmbeddedSoftphone(2)).toBe(true);
    await wrapper.setProps({ allowed: false });
    expect(openEmbeddedSoftphone(2)).toBe(false);
    expect(wrapper.get('input[type=tel]').attributes('disabled')).toBeDefined();
    expect(state.sip.initialize).toBeUndefined();
  });
  it('allows the independently authorized SIP extension while the external API contract remains pending', () => {
    mount(InboxVoicePanel, {
      props: { ...props, capabilities: { sip_webrtc: 'pending_contract' } },
    });
    expect(openEmbeddedSoftphone(1)).toBe(true);
  });
  it('owns and operates the existing SIP session without Contact Center provider capabilities', async () => {
    const wrapper = mount(InboxVoicePanel, {
      props: { ...props, capabilities: {} },
    });
    expect(openEmbeddedSoftphone(1, '1411')).toBe(true);
    await flushPromises();
    await wrapper.get('[data-central-dialer]').trigger('submit');
    expect(state.sip.call).toHaveBeenCalledOnce();
    state.sip.hasCall.value = true;
    state.sip.established.value = true;
    await flushPromises();
    await button(wrapper, 'HOLD').trigger('click');
    expect(state.sip.setHold).toHaveBeenCalledWith(true);
    await flushPromises();
    expect(button(wrapper, 'TRANSFER').attributes('disabled')).toBeUndefined();
    await wrapper.vm.endCall();
    expect(state.sip.hangup).toHaveBeenCalledOnce();
    expect(API.saveCallObservations).not.toHaveBeenCalled();
  });
  it('cannot bypass a selected record capability by requesting the independent session view', async () => {
    state.sip.established.value = true;
    state.sip.hasCall.value = true;
    const wrapper = mount(InboxVoicePanel, {
      props: { ...selected, sessionView: true, capabilities: {} },
    });
    await button(wrapper, 'MUTE').trigger('click');
    await wrapper.vm.endCall();
    expect(state.sip.setMuted).not.toHaveBeenCalled();
    expect(state.sip.hangup).not.toHaveBeenCalled();
  });
  it('does not claim a selected server record when its SIP capability is unavailable', () => {
    mount(InboxVoicePanel, { props: { ...selected, capabilities: {} } });
    expect(openEmbeddedSoftphone(1)).toBe(false);
  });
  it.each(['qualification', 'active', 'incoming', 'initiating'])(
    'blocks starting another call during %s',
    async reason => {
      state.calls.hasActiveCall = reason === 'active';
      state.calls.hasIncomingCall = reason === 'incoming';
      state.initiating.value = reason === 'initiating';
      state.sip.destination.value = '1411';
      const wrapper = mount(InboxVoicePanel, {
        props: { ...props, qualificationPending: reason === 'qualification' },
      });
      await wrapper.get('[data-central-dialer]').trigger('submit');
      expect(state.sip.call).not.toHaveBeenCalled();
    }
  );
  it('presents incoming identity and real answer/reject actions only in its Account', async () => {
    state.sip.incoming.value = true;
    state.sip.hasCall.value = true;
    const wrapper = mount(InboxVoicePanel, { props });
    await flushPromises();
    expect(wrapper.emitted('open')).toHaveLength(1);
    expect(wrapper.get('[data-voice-status]').text()).toContain(
      'STATES.incoming'
    );
    await wrapper
      .get('button[aria-label="JRC_CONTACT_CENTER.INBOX_360.ANSWER"]')
      .trigger('click');
    expect(state.sip.answer).toHaveBeenCalledOnce();
    await wrapper.setProps({ accountId: 2 });
    expect(
      wrapper
        .find('button[aria-label="JRC_CONTACT_CENTER.INBOX_360.ANSWER"]')
        .exists()
    ).toBe(false);
    expect(wrapper.vm.canEnd).toBe(false);
  });
  it('renders the selected active call with identity, status, controls and persisted information', async () => {
    state.sip.established.value = true;
    state.sip.hasCall.value = true;
    const wrapper = mount(InboxVoicePanel, { props: selected });
    expect(wrapper.get('[data-voice-identity]').text()).toContain(
      'Cliente sintético'
    );
    expect(wrapper.text()).toContain('Fila sintética');
    expect(wrapper.text()).toContain('Agente sintético');
    expect(wrapper.get('[data-voice-status]').text()).toContain('03:27');
    await button(wrapper, 'MUTE').trigger('click');
    expect(state.sip.setMuted).toHaveBeenCalledWith(true);
    await flushPromises();
    await button(wrapper, 'HOLD').trigger('click');
    expect(state.sip.setHold).toHaveBeenCalledWith(true);
    await flushPromises();
    await button(wrapper, 'KEYPAD').trigger('click');
    await flushPromises();
    await wrapper.get('[data-call-keypad] button').trigger('click');
    expect(state.sip.pressKey).toHaveBeenCalledWith('1');
  });
  it.each(['account', 'session', 'capability', 'permission'])(
    'prevents selected-call control with mismatched %s',
    async mismatch => {
      state.sip.established.value = true;
      state.sip.hasCall.value = true;
      if (mismatch === 'account') state.sip.accountId.value = 2;
      if (mismatch === 'session') state.sip.callId.value = 'different';
      const wrapper = mount(InboxVoicePanel, {
        props: {
          ...selected,
          ...(mismatch === 'capability'
            ? { capabilities: { sip_webrtc: 'pending_contract' } }
            : {}),
          ...(mismatch === 'permission' ? { allowed: false } : {}),
        },
      });
      expect(button(wrapper, 'MUTE').attributes('disabled')).toBeDefined();
      await button(wrapper, 'MUTE').trigger('click');
      await wrapper.vm.endCall();
      expect(state.sip.setMuted).not.toHaveBeenCalled();
      expect(state.sip.hangup).not.toHaveBeenCalled();
    }
  );
  it('distinguishes ambiguous customers without selecting the first match', () => {
    const wrapper = mount(InboxVoicePanel, {
      props: { ...selected, ambiguous: true },
    });
    expect(wrapper.get('[data-voice-identity]').text()).toContain(
      'JRC_CONTACT_CENTER.CALL.AMBIGUOUS'
    );
    expect(wrapper.get('[data-voice-identity]').text()).not.toContain(
      'Cliente sintético'
    );
  });
  it('reuses the transfer service with the human extension and supported mode', async () => {
    state.sip.established.value = true;
    state.sip.hasCall.value = true;
    const wrapper = mount(InboxVoicePanel, { props: selected });
    await button(wrapper, 'TRANSFER').trigger('click');
    await flushPromises();
    await wrapper.get('input[inputmode=numeric]').setValue('1411');
    await wrapper.get('select').setValue('supervised');
    await wrapper
      .get('input[inputmode=numeric]')
      .element.closest('form')
      .dispatchEvent(new Event('submit', { bubbles: true, cancelable: true }));
    await flushPromises();
    expect(state.sip.transferCall).toHaveBeenCalledWith('supervised', '1411');
  });
  it('saves observations, rereads the saved content on remount, and preserves edits on conflicts', async () => {
    API.saveCallObservations.mockResolvedValue({
      data: {
        item: {
          ...record,
          lock_version: 4,
          metadata: { attendance_observations: { text: 'Atualizado' } },
        },
      },
    });
    let wrapper = mount(InboxVoicePanel, { props: selected });
    expect(wrapper.get('textarea').element.value).toBe('Texto salvo');
    await wrapper.get('textarea').setValue('Atualizado');
    await wrapper.get('[data-call-observations]').trigger('submit');
    await flushPromises();
    expect(API.saveCallObservations).toHaveBeenCalledWith(1, 7, {
      text: 'Atualizado',
      lock_version: 3,
    });
    const saved = wrapper.emitted('updated')[0][0];
    wrapper.unmount();
    wrapper = mount(InboxVoicePanel, {
      props: { ...selected, callRecord: saved },
    });
    expect(wrapper.get('textarea').element.value).toBe('Atualizado');
    API.saveCallObservations.mockRejectedValue({ response: { status: 409 } });
    await wrapper.get('textarea').setValue('Não perder');
    await wrapper.get('[data-call-observations]').trigger('submit');
    await flushPromises();
    expect(wrapper.get('textarea').element.value).toBe('Não perder');
    expect(wrapper.get('[role=alert]').text()).toContain('NOTE_CONFLICT');
  });
  it('does not move an old save result into another Account or call', async () => {
    let resolve;
    API.saveCallObservations.mockReturnValue(
      new Promise(done => {
        resolve = done;
      })
    );
    const wrapper = mount(InboxVoicePanel, { props: selected });
    await wrapper.get('textarea').setValue('Pendente');
    await wrapper.get('[data-call-observations]').trigger('submit');
    await wrapper.setProps({
      accountId: 2,
      nativeCallId: 8,
      callRecord: { ...record, id: 8, metadata: {} },
    });
    resolve({ data: { item: record } });
    await flushPromises();
    expect(wrapper.emitted('updated')).toBeUndefined();
    expect(wrapper.get('textarea').element.value).toBe('');
  });
  it('requires a persisted authorized call record before saving observations', async () => {
    state.sip.hasCall.value = true;
    const wrapper = mount(InboxVoicePanel, { props });
    expect(wrapper.get('textarea').attributes('disabled')).toBeDefined();
    await wrapper.get('[data-call-observations]').trigger('submit');
    expect(API.saveCallObservations).not.toHaveBeenCalled();
  });
  it('keeps a clearly unsaved draft while the server attendance identity is pending', async () => {
    state.sip.hasCall.value = true;
    const pending = { ...props, draftUserId: 94, notesOnly: true };
    const first = mount(InboxVoicePanel, { props: pending });
    expect(first.get('textarea').attributes('disabled')).toBeUndefined();
    await first.get('textarea').setValue('Rascunho durante correlação');
    await first.get('[data-call-observations]').trigger('submit');
    expect(API.saveCallObservations).not.toHaveBeenCalled();
    first.unmount();
    const reopened = mount(InboxVoicePanel, { props: pending });
    expect(reopened.get('textarea').element.value).toBe(
      'Rascunho durante correlação'
    );
    expect(reopened.text()).toContain('SOFTPHONE.CENTRAL.NOTES_PENDING');
  });
});
describe('terminated SIP timing', () => {
  it('freezes the observed session duration until the backend confirms its end', async () => {
    state.sip.established.value = true;
    state.sip.hasCall.value = true;
    const wrapper = mount(InboxVoicePanel, {
      props: { ...selected, elapsed: '00:03:29' },
    });
    await flushPromises();
    state.sip.established.value = false;
    state.sip.hasCall.value = false;
    state.sip.sessionState.value = 'Terminated';
    state.sip.duration.value = '00:00';
    await wrapper.setProps({ elapsed: '00:04:00' });
    expect(wrapper.get('[data-voice-status]').text()).toContain('STATES.ended');
    expect(wrapper.get('[data-voice-status]').text()).toContain('03:27');
    expect(wrapper.get('[data-voice-status]').text()).not.toContain('00:04:00');
    await wrapper.setProps({
      callRecord: { ...record, ended_at: '2026-10-23T12:03:28Z' },
      elapsed: '00:03:28',
    });
    expect(wrapper.get('[data-voice-status]').text()).toContain('00:03:28');
  });
});
describe('voice list composition', () => {
  it('lists Voice before WhatsApp with selection, phone, state and real duration, without a dialer', async () => {
    const wrapper = mount(InboxChannelGroups, {
      props: {
        calls: [record],
        channels: [
          { key: 'whatsapp', label: 'WhatsApp' },
          { key: 'voice', label: 'Voz' },
        ],
        currentCallId: 7,
        selectedCustomerName: 'Cliente sintético',
        now: Date.parse('2026-10-23T12:03:27Z'),
        inboxFor: () => ({}),
      },
    });
    const group = wrapper.findAll('section')[0];
    expect(group.attributes('data-channel')).toBe('voice');
    expect(group.text()).toContain('Cliente sintético');
    expect(group.text()).toContain('1410');
    expect(group.text()).toContain('00:03:27');
    expect(group.find('input').exists()).toBe(false);
    expect(group.get('[aria-pressed=true]').exists()).toBe(true);
    await group.get('[aria-pressed=true]').trigger('click');
    expect(wrapper.emitted('selectCall')[0][0]).toEqual(record);
  });

  it('blocks new outgoing calls while qualification is unverified and permits a verified retry', async () => {
    state.sip.destination.value = '1411';
    const wrapper = mount(InboxVoicePanel, {
      props: { ...props, qualificationUnverified: true },
    });
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.COMMON.ERROR');
    expect(wrapper.text()).not.toContain(
      'SOFTPHONE.INBOX.QUALIFICATION_PENDING'
    );
    await wrapper.get('[data-central-dialer]').trigger('submit');
    expect(state.sip.call).not.toHaveBeenCalled();
    await wrapper.setProps({ qualificationUnverified: false });
    await wrapper.get('[data-central-dialer]').trigger('submit');
    expect(state.sip.call).toHaveBeenCalledOnce();
  });
  it('blocks answering but still permits rejecting an incoming call while qualification is unverified', async () => {
    state.sip.hasCall.value = true;
    state.sip.incoming.value = true;
    const wrapper = mount(InboxVoicePanel, {
      props: { ...props, qualificationUnverified: true },
    });
    const answer = wrapper.get(
      '[aria-label="JRC_CONTACT_CENTER.INBOX_360.ANSWER"]'
    );
    expect(answer.attributes('disabled')).toBeDefined();
    await answer.trigger('click');
    expect(state.sip.answer).not.toHaveBeenCalled();
    const reject = wrapper
      .findAll('button')
      .find(item => item.text() === 'SOFTPHONE.CENTRAL.REJECT');
    expect(reject.attributes('disabled')).toBeUndefined();
    await reject.trigger('click');
    expect(state.sip.reject).toHaveBeenCalledOnce();
    expect(state.sip.hangup).not.toHaveBeenCalled();
  });
  it('preserves ending an established call while qualification cannot be revalidated', async () => {
    state.sip.hasCall.value = true;
    state.sip.established.value = true;
    const wrapper = mount(InboxVoicePanel, {
      props: { ...props, qualificationUnverified: true },
    });
    await wrapper.vm.endCall();
    expect(state.sip.hangup).toHaveBeenCalledOnce();
    expect(state.sip.answer).not.toHaveBeenCalled();
  });
});
