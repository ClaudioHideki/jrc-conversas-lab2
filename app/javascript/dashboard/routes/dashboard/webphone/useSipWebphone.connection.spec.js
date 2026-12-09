import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

const mock = vi.hoisted(() => ({
  callbacks: null,
  connect: vi.fn(),
  disconnect: vi.fn(),
  transfer: vi.fn(),
  call: vi.fn(),
  answer: vi.fn(),
  logCallTiming: vi.fn(),
  acwEnabled: false,
  acwPending: false,
  agentState: vi.fn(),
  sendDtmf: vi.fn(),
  clearNotification: vi.fn(),
}));
vi.mock('./SipClient', () => ({
  SipClient: class {
    constructor(callbacks) {
      mock.callbacks = callbacks;
      this.connect = mock.connect;
      this.disconnect = mock.disconnect;
      this.transfer = mock.transfer;
      this.call = mock.call;
      this.answer = mock.answer;
      this.logCallTiming = mock.logCallTiming;
      this.sendDtmf = mock.sendDtmf;
    }
  },
}));
vi.mock('dashboard/api/sipCredentials', () => ({
  default: {
    getMine: async () => ({
      data: {
        configured: true,
        enabled: true,
        contact_center_enabled: mock.acwEnabled,
        contact_center_acw_pending: mock.acwPending,
        extension: '101',
        password: 'SYNTHETIC_SECRET',
      },
    }),
  },
}));
vi.mock('./callNotification', () => ({
  notifyIncomingCall: vi.fn(),
  clearIncomingCallNotification: mock.clearNotification,
}));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { agentState: mock.agentState },
}));

describe('softphone reconnect coordinator', () => {
  let api;
  beforeEach(async () => {
    vi.resetModules();
    vi.useFakeTimers();
    vi.clearAllMocks();
    mock.acwEnabled = false;
    mock.acwPending = false;
    mock.agentState.mockResolvedValue({
      data: { account_id: 1, item: { state: 'available' } },
    });
    window.localStorage.clear();
    vi.spyOn(navigator, 'onLine', 'get').mockReturnValue(true);
    mock.connect.mockImplementation(async () => {
      mock.callbacks.onRegister('Registered');
    });
    mock.disconnect.mockImplementation(async () => {
      mock.callbacks.onTransport('Desconectado');
      mock.callbacks.onRegister('Não registrado');
    });
    mock.transfer.mockResolvedValue(undefined);
    mock.call.mockResolvedValue(undefined);
    api = (await import('./useSipWebphone')).useSipWebphone();
    await api.initialize(1);
  });
  afterEach(async () => {
    await api.shutdown();
    vi.clearAllTimers();
    vi.useRealTimers();
    vi.restoreAllMocks();
  });
  it('exposes the active Account reactively and clears it on shutdown', async () => {
    expect(api.accountId.value).toBe(1);
    await api.initialize(2);
    expect(api.accountId.value).toBe(2);
    await api.shutdown();
    expect(api.accountId.value).toBeUndefined();
  });
  it('does not disconnect or replace a live session when another Account is selected', async () => {
    mock.callbacks.onSession({
      state: 'Established',
      remote: 'synthetic-party',
      direction: 'entrada',
      callId: 'synthetic-call-a',
    });
    mock.callbacks.onEstablished();
    mock.disconnect.mockClear();
    await api.initialize(2);
    expect(mock.disconnect).not.toHaveBeenCalled();
    expect(api.accountId.value).toBe(1);
    expect(api.hasCall.value).toBe(true);
    expect(api.errorMessage.value).toContain('Finalize a ligação');
  });
  it('reconnects after Registered to Unregistered without a transport disconnect', async () => {
    mock.callbacks.onRegister('Unregistered');
    expect(api.reconnecting.value).toBe(true);
    await vi.advanceTimersByTimeAsync(999);
    expect(mock.connect).toHaveBeenCalledTimes(1);
    await vi.advanceTimersByTimeAsync(1);
    expect(mock.connect).toHaveBeenCalledTimes(2);
    expect(api.registered.value).toBe(true);
  });
  it('does not reconnect after voluntary disconnect or logout', async () => {
    await api.disconnect();
    mock.callbacks.onRegister('Unregistered');
    window.dispatchEvent(new Event('online'));
    await vi.advanceTimersByTimeAsync(60000);
    expect(mock.connect).toHaveBeenCalledTimes(1);
    await api.shutdown();
    mock.callbacks.onRegister('Unregistered');
    await vi.advanceTimersByTimeAsync(60000);
    expect(mock.connect).toHaveBeenCalledTimes(1);
  });
  it('does not reconnect when the extension is switched off', async () => {
    await api.turnOffExtension();
    mock.callbacks.onRegister('Unregistered');
    await vi.advanceTimersByTimeAsync(60000);
    expect(mock.connect).toHaveBeenCalledTimes(1);
    expect(
      window.localStorage.getItem('jrc-softphone-extension:1:enabled')
    ).toBe('false');
  });
  it('disconnects for a pause, suppresses retries and reconnects when available', async () => {
    const { voiceShellState } = await import('./voiceShell');
    const context = { capabilities: { operate: true } };
    voiceShellState.value = {
      accountId: 1,
      context,
      agent: { state: 'paused', reason_code: 'coffee' },
    };
    await vi.advanceTimersByTimeAsync(0);
    expect(mock.disconnect).toHaveBeenCalledOnce();
    window.dispatchEvent(new Event('online'));
    await vi.advanceTimersByTimeAsync(10000);
    expect(mock.connect).toHaveBeenCalledTimes(1);
    voiceShellState.value = {
      accountId: 1,
      context,
      agent: { state: 'available' },
    };
    await vi.advanceTimersByTimeAsync(1);
    expect(mock.connect).toHaveBeenCalledTimes(2);
  });

  it('disconnects when the page closes and suppresses automatic reconnects', async () => {
    window.dispatchEvent(new Event('pagehide'));
    await vi.advanceTimersByTimeAsync(0);
    expect(mock.disconnect).toHaveBeenCalledOnce();
    window.dispatchEvent(new Event('online'));
    await vi.advanceTimersByTimeAsync(10000);
    expect(mock.connect).toHaveBeenCalledTimes(1);
  });
  it('does not register on opening when the saved state is paused', async () => {
    await api.shutdown();
    mock.connect.mockClear();
    mock.acwEnabled = true;
    mock.agentState.mockResolvedValue({
      data: { account_id: 1, item: { state: 'paused' } },
    });
    await api.initialize(1);
    expect(mock.connect).not.toHaveBeenCalled();
  });
  it('stops automatic retries for permanent rejection and allows explicit retry', async () => {
    mock.callbacks.onRegister('Unregistered');
    mock.callbacks.onRegistrationFailure({ permanent: true });
    window.dispatchEvent(new Event('online'));
    await vi.advanceTimersByTimeAsync(60000);
    expect(mock.connect).toHaveBeenCalledTimes(1);
    await api.turnOnExtension();
    expect(mock.connect).toHaveBeenCalledTimes(2);
  });
  it('respects Retry-After even when online arrives', async () => {
    mock.callbacks.onRegister('Unregistered', { retryAfterMs: 90000 });
    mock.callbacks.onRegistrationFailure({
      permanent: false,
      retryAfterMs: 90000,
    });
    window.dispatchEvent(new Event('online'));
    await vi.advanceTimersByTimeAsync(89999);
    expect(mock.connect).toHaveBeenCalledTimes(1);
    await vi.advanceTimersByTimeAsync(1);
    expect(mock.connect).toHaveBeenCalledTimes(2);
  });
  it('backs off transient failures instead of looping', async () => {
    mock.connect.mockRejectedValue(new Error('temporary transport failure'));
    mock.callbacks.onTransport('Desconectado');
    await vi.advanceTimersByTimeAsync(1000);
    expect(mock.connect).toHaveBeenCalledTimes(2);
    await vi.advanceTimersByTimeAsync(1999);
    expect(mock.connect).toHaveBeenCalledTimes(2);
    await vi.advanceTimersByTimeAsync(1);
    expect(mock.connect).toHaveBeenCalledTimes(3);
  });
  it('keeps a pending REGISTER exclusive and cancels it before retrying after watchdog', async () => {
    let resolveConnection;
    mock.connect.mockImplementation(
      () =>
        new Promise(resolve => {
          resolveConnection = resolve;
        })
    );
    mock.callbacks.onTransport('Desconectado');
    await vi.advanceTimersByTimeAsync(1000);
    await api.connect();
    mock.callbacks.onRegister('Unregistered');
    await vi.advanceTimersByTimeAsync(19999);
    expect(mock.connect).toHaveBeenCalledTimes(2);
    await vi.advanceTimersByTimeAsync(1);
    expect(mock.disconnect).toHaveBeenCalledOnce();
    resolveConnection();
    await Promise.resolve();
    await api.turnOffExtension();
  });
  it('returns failure to the transfer UI instead of treating swallowed errors as success', async () => {
    mock.transfer.mockRejectedValue(new Error('transfer failed'));
    await expect(api.transferCall('supervised', '202')).resolves.toBe(false);
    expect(api.errorMessage.value).toBe('transfer failed');
    mock.transfer.mockResolvedValue(undefined);
    await expect(api.transferCall('immediate', '202')).resolves.toBe(true);
  });
  it.each(['supervised', 'immediate'])(
    'passes the human extension unchanged to the native SIP client for %s',
    async mode => {
      await expect(api.transferCall(mode, '1410')).resolves.toBe(true);
      expect(mock.transfer).toHaveBeenCalledOnce();
      expect(mock.transfer).toHaveBeenCalledWith(mode, '1410');
      expect(api.credential.value.extension).toBe('101');
    }
  );
  it('does not send another transfer or keypad tones while a transfer is pending', async () => {
    mock.callbacks.onTransferPending(true);
    mock.callbacks.onEstablished();
    await expect(api.transferCall('supervised', '202')).resolves.toBe(false);
    await api.pressKey('5');
    expect(mock.transfer).not.toHaveBeenCalled();
    expect(mock.sendDtmf).not.toHaveBeenCalled();
  });
  it.each([
    ['NotAllowedError', 'negado'],
    ['NotFoundError', 'Nenhum microfone'],
    ['NotReadableError', 'indisponível'],
  ])('explains microphone failure %s', async (name, expected) => {
    mock.call.mockRejectedValue(
      Object.assign(new Error('browser detail'), { name })
    );
    await api.call();
    expect(api.errorMessage.value).toContain(expected);
  });
  it('clears call notifications on answer and end', () => {
    mock.callbacks.onEstablished();
    mock.callbacks.onEnded();
    expect(mock.clearNotification).toHaveBeenCalledTimes(2);
  });
  it('blocks native originate and answer using fresh persisted ACW state', async () => {
    await api.shutdown();
    mock.acwEnabled = true;
    await api.initialize(1);
    mock.acwPending = true;
    await expect(api.call()).resolves.toBe(false);
    expect(mock.logCallTiming).toHaveBeenCalledWith(
      'Validação do pós-atendimento',
      expect.any(Number)
    );
    await expect(api.answer()).resolves.toBe(false);
    expect(api.errorMessage.value).toContain('qualificação pendente');
    expect(mock.call).not.toHaveBeenCalled();
    expect(mock.answer).not.toHaveBeenCalled();
    mock.acwPending = false;
    await api.answer();
    expect(mock.answer).toHaveBeenCalledTimes(1);
  });
});
