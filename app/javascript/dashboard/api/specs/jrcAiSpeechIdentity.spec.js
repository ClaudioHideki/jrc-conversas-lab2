import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import API from '../jrcAi';

const get = vi.fn();
const patch = vi.fn();
beforeEach(() => {
  get.mockReset().mockResolvedValue({ data: {} });
  patch.mockReset().mockResolvedValue({ data: {} });
  vi.stubGlobal('axios', { get, patch });
});
afterEach(() => vi.unstubAllGlobals());

describe('explicit account identity for native AI speech settings', () => {
  it('reads the provider list for the captured account', async () => {
    await API.providers('1');
    expect(get).toHaveBeenCalledExactlyOnceWith(
      '/api/v1/accounts/1/jrc_ai/providers'
    );
  });

  it('reads usage for the same captured account during a route change', async () => {
    await API.usage('2');
    expect(get).toHaveBeenCalledExactlyOnceWith(
      '/api/v1/accounts/2/jrc_ai/usage'
    );
  });

  it('reloads the exact provider without rounding its native identity', async () => {
    await API.provider('9007199254740993', '2');
    expect(get).toHaveBeenCalledExactlyOnceWith(
      '/api/v1/accounts/2/jrc_ai/providers/9007199254740993',
      { headers: { 'Cache-Control': 'no-cache' } }
    );
    get.mockClear();
    ['../1', '0', '9007199254740993'].forEach(accountId => {
      expect(() => API.provider('21', accountId)).toThrow(
        'Invalid account context'
      );
      expect(() => API.configureSpeech('21', {}, accountId)).toThrow(
        'Invalid account context'
      );
    });
    expect(get).not.toHaveBeenCalled();
    expect(patch).not.toHaveBeenCalled();
  });

  it('writes the explicit reviewed payload to the captured account only', async () => {
    const payload = {
      speech: { enabled: true, model: 'tts-1' },
      expected_revision: 'a'.repeat(64),
    };
    await API.configureSpeech('9007199254740993', payload, '1');
    expect(patch).toHaveBeenCalledExactlyOnceWith(
      '/api/v1/accounts/1/jrc_ai/providers/9007199254740993/speech_configuration',
      payload
    );
    expect(get).not.toHaveBeenCalled();
  });
});
