import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, h, ref } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import { useAudioSynthesisDraft } from './useAudioSynthesisDraft';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: Object.fromEntries(
    [
      'institutionalSpeechConfiguration',
      'generateInstitutionalSpeech',
      'institutionalSpeechRequest',
      'institutionalSpeechPreview',
      'cancelInstitutionalSpeech',
    ].map(name => [name, vi.fn()])
  ),
}));
let wrappers;
let counter;
const checksum = 'cc'.repeat(32);
const buffer = () => new TextEncoder().encode('SYNTHETIC WAV');
const descriptor = () => ({
  account_id: '1',
  item: {
    unit_id: '10',
    adapter: 'openai_speech_v1',
    provider_id: '7',
    model: 'gpt-4o-mini-tts',
    voices: ['alloy', 'coral'],
    maximum_characters: 4096,
    speed_minimum: 0.25,
    speed_maximum: 4,
    instructions_supported: true,
  },
});
const receipt = (key, parameters, changes = {}) => ({
  data: {
    account_id: '1',
    item: {
      id: '99',
      unit_id: '10',
      request_key: key,
      state: 'ready',
      input_parameters: parameters,
      provider_id: '7',
      model: 'gpt-4o-mini-tts',
      automatic_retry_allowed: false,
      output_sha256: checksum,
      byte_size: buffer().byteLength,
      content_type: 'audio/wav',
      ...changes,
    },
  },
});
const audio = (type = 'audio/wav', contents = buffer()) => {
  const blob = new Blob([contents], { type });
  Object.defineProperty(blob, 'arrayBuffer', {
    value: async () => contents.buffer,
  });
  return blob;
};
const fixture = async () => {
  const inputs = {
    accountId: ref('1'),
    unitId: ref('10'),
    contextKey: ref('SYNTHETIC actor authority'),
    disabled: ref(false),
    maxBytes: ref(100),
    onSelected: vi.fn(),
    onDiscard: vi.fn(),
    onBusy: vi.fn(),
    onDenied: vi.fn(),
  };
  let draft;
  wrappers.push(
    mount(
      defineComponent({
        setup() {
          draft = useAudioSynthesisDraft(inputs);
          return () => h('div');
        },
      })
    )
  );
  await draft.configure();
  draft.text.value = 'SYNTHETIC message';
  draft.voice.value = 'alloy';
  return { draft, ...inputs };
};
beforeEach(() => {
  wrappers = [];
  counter = 0;
  vi.resetAllMocks();
  vi.stubGlobal('crypto', {
    randomUUID: vi.fn(() => {
      counter += 1;
      return 'synthetic-speech-request-' + counter;
    }),
    subtle: { digest: vi.fn(async () => new Uint8Array(32).fill(204).buffer) },
  });
  vi.stubGlobal('URL', {
    createObjectURL: vi.fn(() => 'blob:SYNTHETIC-audio'),
    revokeObjectURL: vi.fn(),
  });
  API.institutionalSpeechConfiguration.mockResolvedValue({
    data: descriptor(),
  });
  API.generateInstitutionalSpeech.mockImplementation(
    async (_account, _unit, key, input) => receipt(key, input)
  );
  API.institutionalSpeechPreview.mockImplementation(async () => ({
    data: audio(),
  }));
  API.cancelInstitutionalSpeech.mockImplementation(
    async (_account, _unit, key) => receipt(key, {}, { state: 'cancelled' })
  );
});
afterEach(async () => {
  wrappers.forEach(wrapper => wrapper.unmount());
  await flushPromises();
  vi.unstubAllGlobals();
});

describe('current-unit institutional speech draft uses the native receipt and bytes', () => {
  it('loads only the authorized unit descriptor and requires an explicit voice', async () => {
    const { draft } = await fixture();
    expect(API.institutionalSpeechConfiguration).toHaveBeenCalledWith(
      '1',
      '10',
      expect.any(AbortSignal)
    );
    draft.voice.value = '';
    expect(draft.canGenerate.value).toBe(false);
    expect(API.generateInstitutionalSpeech).not.toHaveBeenCalled();
  });

  it('generates once, verifies the returned checksum and stages an actual WAV File', async () => {
    const { draft, onSelected } = await fixture();
    await draft.generate();
    expect(API.generateInstitutionalSpeech).toHaveBeenCalledTimes(1);
    expect(crypto.subtle.digest).toHaveBeenCalledOnce();
    const [algorithm, receivedBytes] = crypto.subtle.digest.mock.calls[0];
    expect(algorithm).toBe('SHA-256');
    expect(Object.prototype.toString.call(receivedBytes)).toBe(
      '[object ArrayBuffer]'
    );
    expect(Array.from(new Uint8Array(receivedBytes))).toEqual(
      Array.from(buffer())
    );
    expect(onSelected).toHaveBeenCalledWith({
      file: expect.any(File),
      receipt: expect.objectContaining({
        output_sha256: checksum,
        state: 'ready',
      }),
    });
    expect(onSelected.mock.calls[0][0].file.size).toBe(buffer().byteLength);
    expect(draft.previewUrl.value).toBe('blob:SYNTHETIC-audio');
  });

  it('does not charge a second generation when the button is activated twice', async () => {
    const { draft } = await fixture();
    let finish;
    API.generateInstitutionalSpeech.mockImplementationOnce(
      (_account, _unit, key, input) =>
        new Promise(resolve => {
          finish = () => resolve(receipt(key, input));
        })
    );
    const first = draft.generate();
    await flushPromises();
    await draft.generate();
    expect(API.generateInstitutionalSpeech).toHaveBeenCalledTimes(1);
    finish();
    await first;
  });

  it('preserves all input on an uncertain POST and does not automatically repeat it', async () => {
    const { draft } = await fixture();
    draft.instructions.value = 'SYNTHETIC speaking instruction';
    API.generateInstitutionalSpeech.mockRejectedValueOnce(
      new Error('SYNTHETIC connection interrupted')
    );
    await draft.generate();
    expect(draft.state.value).toBe('unknown');
    expect(draft.text.value).toBe('SYNTHETIC message');
    expect(draft.instructions.value).toBe('SYNTHETIC speaking instruction');
    expect(draft.canGenerate.value).toBe(false);
    expect(API.generateInstitutionalSpeech).toHaveBeenCalledTimes(1);
  });

  it('recovers the same request through GET without repeating the provider POST', async () => {
    const { draft, onSelected } = await fixture();
    API.generateInstitutionalSpeech.mockRejectedValueOnce(
      new Error('SYNTHETIC lost reply')
    );
    await draft.generate();
    const [, , key, input] = API.generateInstitutionalSpeech.mock.calls[0];
    API.institutionalSpeechRequest.mockResolvedValueOnce(receipt(key, input));
    await draft.recover();
    expect(API.institutionalSpeechRequest).toHaveBeenCalledWith('1', '10', key);
    expect(API.generateInstitutionalSpeech).toHaveBeenCalledTimes(1);
    expect(onSelected).toHaveBeenCalledOnce();
  });

  it.each([
    [
      'foreign account',
      response => {
        response.data.account_id = '2';
      },
    ],
    [
      'foreign unit',
      response => {
        response.data.item.unit_id = '11';
      },
    ],
    [
      'wrong request',
      response => {
        response.data.item.request_key = 'synthetic-wrong-request';
      },
    ],
    [
      'wrong input',
      response => {
        response.data.item.input_parameters = { text: 'SYNTHETIC other' };
      },
    ],
    [
      'oversized declared output',
      response => {
        response.data.item.byte_size = 101;
      },
    ],
    [
      'missing digest',
      response => {
        response.data.item.output_sha256 = null;
      },
    ],
    [
      'automatic retry grant',
      response => {
        response.data.item.automatic_retry_allowed = true;
      },
    ],
  ])(
    'refuses a %s receipt without staging bytes for saving',
    async (_name, tamper) => {
      const { draft, onSelected } = await fixture();
      API.generateInstitutionalSpeech.mockImplementationOnce(
        async (_account, _unit, key, input) => {
          const result = receipt(key, input);
          tamper(result);
          return result;
        }
      );
      await draft.generate();
      expect(onSelected).not.toHaveBeenCalled();
      expect(draft.error.value).toBe('RECOVER_REQUIRED');
    }
  );

  it.each(['audio/mpeg', 'application/json'])(
    'refuses preview MIME %s',
    async type => {
      const { draft, onSelected } = await fixture();
      API.institutionalSpeechPreview.mockResolvedValueOnce({
        data: audio(type),
      });
      await draft.generate();
      expect(onSelected).not.toHaveBeenCalled();
      expect(draft.previewUrl.value).toBe('');
    }
  );

  it('refuses byte substitution even if the returned metadata has the right size', async () => {
    const { draft, onSelected } = await fixture();
    crypto.subtle.digest.mockResolvedValueOnce(
      new Uint8Array(32).fill(0).buffer
    );
    await draft.generate();
    expect(onSelected).not.toHaveBeenCalled();
    expect(URL.createObjectURL).not.toHaveBeenCalled();
  });

  it('immediately invalidates the selection when the message changes', async () => {
    const { draft, onDiscard } = await fixture();
    await draft.generate();
    onDiscard.mockClear();
    draft.text.value = 'SYNTHETIC revised text';
    expect(onDiscard).toHaveBeenCalledOnce();
    expect(URL.revokeObjectURL).toHaveBeenCalledWith('blob:SYNTHETIC-audio');
    expect(draft.previewUrl.value).toBe('');
  });

  it('clears private input and output on current unit and actor-scope changes', async () => {
    const { draft, unitId, onDiscard } = await fixture();
    await draft.generate();
    unitId.value = '11';
    await flushPromises();
    expect(draft.text.value).toBe('');
    expect(draft.voice.value).toBe('');
    expect(draft.previewUrl.value).toBe('');
    expect(onDiscard).toHaveBeenCalled();
  });

  it('does not stage a late response after the account changed', async () => {
    const { draft, accountId, onSelected } = await fixture();
    let finish;
    API.generateInstitutionalSpeech.mockImplementationOnce(
      (_account, _unit, key, input) =>
        new Promise(resolve => {
          finish = () => resolve(receipt(key, input));
        })
    );
    const pending = draft.generate();
    await flushPromises();
    accountId.value = '2';
    await flushPromises();
    finish();
    await pending;
    expect(onSelected).not.toHaveBeenCalled();
  });

  it('removes the local preview immediately when native authority is withdrawn', async () => {
    const { draft, disabled, onDiscard } = await fixture();
    await draft.generate();
    onDiscard.mockClear();
    disabled.value = true;
    expect(draft.previewUrl.value).toBe('');
    expect(onDiscard).toHaveBeenCalledOnce();
    expect(draft.canGenerate.value).toBe(false);
  });

  it('honors current API denials instead of exposing a stale preview', async () => {
    const { draft, onDenied, onSelected } = await fixture();
    API.institutionalSpeechPreview.mockRejectedValueOnce({
      response: { status: 403 },
    });
    await draft.generate();
    expect(onDenied).toHaveBeenCalledOnce();
    expect(onSelected).not.toHaveBeenCalled();
  });

  it('passes speaking instructions only when the actual descriptor supports them', async () => {
    const value = descriptor();
    value.item.instructions_supported = false;
    API.institutionalSpeechConfiguration.mockResolvedValueOnce({ data: value });
    const { draft } = await fixture();
    draft.instructions.value = 'SYNTHETIC unsupported instruction';
    await draft.generate();
    expect(API.generateInstitutionalSpeech.mock.calls[0][3]).not.toHaveProperty(
      'instructions'
    );
  });

  it('keeps processing as a visible pending result without automatic polling or resending', async () => {
    const { draft, onSelected } = await fixture();
    API.generateInstitutionalSpeech.mockImplementationOnce(
      async (_account, _unit, key, input) =>
        receipt(key, input, { state: 'processing', output_sha256: null })
    );
    await draft.generate();
    expect(draft.state.value).toBe('processing');
    expect(onSelected).not.toHaveBeenCalled();
    expect(API.institutionalSpeechRequest).not.toHaveBeenCalled();
    expect(draft.canGenerate.value).toBe(false);
  });

  it('requires an explicit review before a new attempt following an uncertain outcome', async () => {
    const { draft } = await fixture();
    API.generateInstitutionalSpeech.mockImplementationOnce(
      async (_account, _unit, key, input) =>
        receipt(key, input, { state: 'uncertain', output_sha256: null })
    );
    await draft.generate();
    expect(draft.canGenerate.value).toBe(false);
    draft.newAttemptReviewed.value = true;
    expect(draft.canGenerate.value).toBe(true);
    await draft.generate();
    expect(API.cancelInstitutionalSpeech).toHaveBeenCalledWith(
      '1',
      '10',
      'synthetic-speech-request-1'
    );
    expect(API.generateInstitutionalSpeech).toHaveBeenCalledTimes(2);
    expect(API.generateInstitutionalSpeech.mock.calls[1][2]).not.toBe(
      API.generateInstitutionalSpeech.mock.calls[0][2]
    );
  });

  it('confirms native cancellation before claiming that an unsaved audio was discarded', async () => {
    const { draft } = await fixture();
    await draft.generate();
    expect(await draft.cancel()).toBe(true);
    expect(draft.receipt.value).toBeNull();
    expect(draft.previewUrl.value).toBe('');
    expect(draft.text.value).toBe('SYNTHETIC message');
  });

  it('preserves the draft when cancellation cannot be confirmed', async () => {
    const { draft } = await fixture();
    await draft.generate();
    API.cancelInstitutionalSpeech.mockRejectedValueOnce(
      new Error('SYNTHETIC unavailable')
    );
    expect(await draft.cancel()).toBe(false);
    expect(draft.receipt.value.state).toBe('ready');
    expect(draft.text.value).toBe('SYNTHETIC message');
    expect(draft.error.value).toBe('CANCEL_ERROR');
  });

  it('does not fabricate speech availability when the account adapter is unsupported', async () => {
    const value = descriptor();
    value.item.adapter = 'synthetic-not-implemented';
    API.institutionalSpeechConfiguration.mockResolvedValueOnce({ data: value });
    const { draft } = await fixture();
    expect(draft.configuration.value).toBeNull();
    expect(draft.canGenerate.value).toBe(false);
    expect(API.generateInstitutionalSpeech).not.toHaveBeenCalled();
  });
  it('preserves input and permits a manually corrected request after definite pre-claim input rejection', async () => {
    const { draft, onSelected } = await fixture();
    API.generateInstitutionalSpeech.mockRejectedValueOnce({
      response: { status: 422, data: { error: 'speech_input_invalid' } },
    });
    await draft.generate();
    expect(draft.state.value).toBe('idle');
    expect(draft.error.value).toBe('INPUT_REJECTED');
    expect(draft.text.value).toBe('SYNTHETIC message');
    expect(onSelected).not.toHaveBeenCalled();
    expect(API.generateInstitutionalSpeech).toHaveBeenCalledTimes(1);
    draft.voice.value = 'coral';
    await draft.generate();
    expect(API.generateInstitutionalSpeech).toHaveBeenCalledTimes(2);
    expect(API.cancelInstitutionalSpeech).not.toHaveBeenCalled();
  });

  it('keeps an uncertain receipt when the provider rejects a request after a durable claim', async () => {
    const { draft } = await fixture();
    API.generateInstitutionalSpeech.mockRejectedValueOnce({
      response: { status: 422, data: { error: 'speech_provider_rejected' } },
    });
    await draft.generate();
    expect(draft.state.value).toBe('unknown');
    expect(draft.canGenerate.value).toBe(false);
    expect(API.generateInstitutionalSpeech).toHaveBeenCalledTimes(1);
  });

  it('does not submit empty speaking instructions or embedded NUL characters', async () => {
    const { draft } = await fixture();
    draft.instructions.value = '   ';
    expect(draft.canGenerate.value).toBe(false);
    draft.instructions.value = '';
    draft.text.value = 'SYNTHETIC\u0000invalid';
    expect(draft.canGenerate.value).toBe(false);
    await draft.generate();
    expect(API.generateInstitutionalSpeech).not.toHaveBeenCalled();
  });
});

describe('cancellation responses remain bound to the draft that requested them', () => {
  it.each(['unitId', 'contextKey'])(
    'does not release the new configuration wait after %s changes',
    async field => {
      const state = await fixture();
      await state.draft.generate();
      const previousKey = state.draft.receipt.value.request_key;
      let completeCancel;
      API.cancelInstitutionalSpeech.mockImplementationOnce(
        () =>
          new Promise(resolve => {
            completeCancel = resolve;
          })
      );
      const cancelled = state.draft.cancel();
      let completeConfiguration;
      API.institutionalSpeechConfiguration.mockImplementationOnce(
        () =>
          new Promise(resolve => {
            completeConfiguration = resolve;
          })
      );
      state[field].value =
        field === 'unitId' ? '11' : 'SYNTHETIC new authority';
      await flushPromises();
      expect(state.draft.busy.value).toBe(true);
      expect(state.draft.configuration.value).toBeNull();
      completeCancel(receipt(previousKey, {}, { state: 'cancelled' }));
      expect(await cancelled).toBe(false);
      expect(state.draft.busy.value).toBe(true);
      expect(state.draft.error.value).toBe('');
      expect(state.onDenied).not.toHaveBeenCalled();
      const next = descriptor();
      next.item.unit_id = state.unitId.value;
      completeConfiguration({ data: next });
      await flushPromises();
      expect(state.draft.busy.value).toBe(false);
      expect(state.draft.configuration.value.unit_id).toBe(state.unitId.value);
    }
  );

  it.each([403, 503])(
    'ignores a stale cancellation HTTP %s after a new unit was authorized',
    async status => {
      const state = await fixture();
      await state.draft.generate();
      let rejectCancel;
      API.cancelInstitutionalSpeech.mockImplementationOnce(
        () =>
          new Promise((_resolve, reject) => {
            rejectCancel = reject;
          })
      );
      const cancelled = state.draft.cancel();
      const next = descriptor();
      next.item.unit_id = '11';
      API.institutionalSpeechConfiguration.mockResolvedValueOnce({
        data: next,
      });
      state.unitId.value = '11';
      await flushPromises();
      state.draft.text.value = 'SYNTHETIC current unit text';
      state.draft.voice.value = 'coral';
      rejectCancel({ response: { status } });
      expect(await cancelled).toBe(false);
      expect(state.draft.error.value).toBe('');
      expect(state.onDenied).not.toHaveBeenCalled();
      expect(state.draft.text.value).toBe('SYNTHETIC current unit text');
      expect(state.draft.configuration.value.unit_id).toBe('11');
      expect(state.draft.canGenerate.value).toBe(true);
    }
  );

  it('preserves a newly generated receipt when an old cancellation returns late', async () => {
    const state = await fixture();
    await state.draft.generate();
    const previousKey = state.draft.receipt.value.request_key;
    let completeCancel;
    API.cancelInstitutionalSpeech.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          completeCancel = resolve;
        })
    );
    const cancelled = state.draft.cancel();
    state.contextKey.value = 'SYNTHETIC newly authorized editor';
    await flushPromises();
    state.draft.text.value = 'SYNTHETIC new authorized generation';
    state.draft.voice.value = 'coral';
    await state.draft.generate();
    const current = state.draft.receipt.value;
    expect(current.request_key).not.toBe(previousKey);
    completeCancel(receipt(previousKey, {}, { state: 'cancelled' }));
    expect(await cancelled).toBe(false);
    expect(state.draft.receipt.value).toBe(current);
    expect(state.draft.previewUrl.value).toBe('blob:SYNTHETIC-audio');
    expect(state.draft.error.value).toBe('');
    expect(state.onDenied).not.toHaveBeenCalled();
  });
});
