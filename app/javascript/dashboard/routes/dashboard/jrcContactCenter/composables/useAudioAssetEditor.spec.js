import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { computed, defineComponent, h, ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import { useAudioAssetEditor } from './useAudioAssetEditor';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    audioAsset: vi.fn(),
    receiveAudioAsset: vi.fn(),
    saveInstitutionalSpeech: vi.fn(),
    receiveAudioVersion: vi.fn(),
    updateAudioAsset: vi.fn(),
    configurationRecord: vi.fn(),
  },
}));
const source = {
  id: '44',
  unit_id: '10',
  name: 'SYNTHETIC original',
  revision: 'a'.repeat(64),
  folder_id: null,
};
const accepted = () => ({
  data: {
    account_id: '1',
    item: source,
    received_version: {
      id: '90',
      audio_asset_id: '44',
      unit_id: '10',
      number: 1,
      source_kind: 'user_upload',
      byte_size: 15,
      sha256: 'f'.repeat(64),
    },
  },
});
const fixture = () => {
  const accountId = ref('1');
  const unitId = ref('10');
  const folderId = ref('');
  const allowed = ref(true);
  const onSaved = vi.fn();
  const onDenied = vi.fn();
  let editor;
  mount(
    defineComponent({
      setup() {
        editor = useAudioAssetEditor({
          accountId,
          unitId,
          folderId,
          canManage: computed(() => allowed.value),
          maxBytes: ref(100),
          onSaved,
          onDenied,
        });
        return () => h('div');
      },
    })
  );
  editor.dialog.value = { open: vi.fn(), close: vi.fn() };
  const file = new File(['SYNTHETIC bytes'], 'SYNTHETIC.wav', {
    type: 'audio/wav',
  });
  const review = () => {
    editor.reviewedDraft.value = editor.fingerprint();
  };
  return {
    editor,
    accountId,
    unitId,
    folderId,
    allowed,
    onSaved,
    onDenied,
    file,
    review,
  };
};
const choose = (editor, file) =>
  editor.chooseFile({ target: { files: [file] } });
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.clearAllMocks();
  API.audioAsset.mockResolvedValue({ data: { item: source } });
  API.configurationRecord.mockResolvedValue({
    data: { item: { ...source, revision: 'b'.repeat(64) } },
  });
  API.receiveAudioAsset.mockResolvedValue(accepted());
  API.receiveAudioVersion.mockResolvedValue(accepted());
  API.updateAudioAsset.mockResolvedValue(accepted());
});

describe('private institutional audio editor delegates all actual authority to the native APIs', () => {
  it('requires a new review for capture provenance while reusing the same typed multipart endpoint', async () => {
    const { editor, file, review } = fixture();
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC recorded message';
    choose(editor, file);
    review();
    expect(editor.canSave.value).toBe(true);
    editor.chooseCapturedFile(file);
    expect(editor.canSave.value).toBe(false);
    expect(editor.sourceKind.value).toBe('browser_capture');
    review();
    API.receiveAudioAsset.mockResolvedValueOnce({
      data: {
        ...accepted().data,
        received_version: {
          ...accepted().data.received_version,
          source_kind: 'browser_capture',
        },
      },
    });
    await editor.save();
    const body = API.receiveAudioAsset.mock.calls[0][1];
    expect(body.get('source_kind')).toBe('browser_capture');
    expect(body.get('file')).toBe(file);
    expect(body.get('asset[name]')).toBe('SYNTHETIC recorded message');
  });

  it('locks capture origin and bytes into an uncertain native receipt and never replaces them silently on retry', async () => {
    const { editor, file, review } = fixture();
    API.receiveAudioAsset.mockRejectedValueOnce({ response: { status: 503 } });
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC uncertain capture';
    editor.chooseCapturedFile(file);
    review();
    await editor.save();
    const sent = API.receiveAudioAsset.mock.calls[0][1];
    choose(
      editor,
      new File(['SYNTHETIC changed'], 'other.wav', { type: 'audio/wav' })
    );
    expect(editor.file.value).toBe(file);
    expect(editor.sourceKind.value).toBe('browser_capture');
    review();
    API.receiveAudioAsset.mockResolvedValueOnce({
      data: {
        ...accepted().data,
        received_version: {
          ...accepted().data.received_version,
          source_kind: 'browser_capture',
        },
      },
    });
    await editor.save();
    expect(API.receiveAudioAsset.mock.calls[1][1]).toBe(sent);
    expect(sent.get('source_kind')).toBe('browser_capture');
  });

  it('clears capture source and bytes on native unit change and creates a new editor session on reopening', async () => {
    const { editor, file, unitId } = fixture();
    await editor.open('upload');
    const session = editor.session.value;
    editor.chooseCapturedFile(file);
    unitId.value = '11';
    await flushPromises();
    expect(editor.file.value).toBeNull();
    expect(editor.sourceKind.value).toBe('user_upload');
    expect(editor.openedScope.value).toBe('');
    await editor.open('upload');
    expect(editor.session.value).toBeGreaterThan(session);
    expect(editor.openedScope.value).toContain('11');
  });

  it('preserves the fresh root folder rather than silently moving a concurrently reorganized audio back to the old folder', async () => {
    const { editor, folderId } = fixture();
    folderId.value = '22';
    await flushPromises();
    await editor.open('edit', source);
    expect(editor.draft.value.folder_id).toBe('');
    expect(editor.selected.value.id).toBe(source.id);
  });
  it.each([
    ['missing receipt', () => ({ data: {} })],
    [
      'wrong capture origin',
      () => ({
        data: {
          ...accepted().data,
          received_version: {
            ...accepted().data.received_version,
            source_kind: 'browser_capture',
          },
        },
      }),
    ],
    [
      'foreign account',
      () => ({ ...accepted(), data: { ...accepted().data, account_id: '2' } }),
    ],
    [
      'wrong unit',
      () => ({
        ...accepted(),
        data: {
          ...accepted().data,
          received_version: {
            ...accepted().data.received_version,
            unit_id: '11',
          },
        },
      }),
    ],
    [
      'wrong byte size',
      () => ({
        ...accepted(),
        data: {
          ...accepted().data,
          received_version: {
            ...accepted().data.received_version,
            byte_size: 14,
          },
        },
      }),
    ],
  ])(
    'preserves private input and refuses silent success on a2xx %s',
    async (_name, response) => {
      const { editor, file, review, onSaved } = fixture();
      API.receiveAudioAsset.mockResolvedValueOnce(response());
      await editor.open('upload');
      editor.draft.value.name = 'SYNTHETIC pending confirmation';
      choose(editor, file);
      review();
      await editor.save();
      expect(editor.error.value).toBe('RECEIPT_ERROR');
      expect(editor.file.value).toBe(file);
      expect(editor.submission.value.get('file')).toBe(file);
      expect(onSaved).not.toHaveBeenCalled();
      expect(API.receiveAudioAsset).toHaveBeenCalledOnce();
    }
  );

  it('unlocks a file explicitly rejected before receipt while retaining its metadata draft', async () => {
    const { editor, file, review } = fixture();
    API.receiveAudioAsset.mockRejectedValueOnce({
      response: {
        status: 422,
        data: { error: 'unsupported_institutional_audio_file' },
      },
    });
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC preserved name';
    choose(editor, file);
    review();
    await editor.save();
    expect(editor.error.value).toBe('INVALID_FILE');
    expect(editor.file.value).toBeNull();
    expect(editor.submission.value).toBeNull();
    expect(editor.draft.value.name).toBe('SYNTHETIC preserved name');
  });
  it('sends the current unit, reviewed metadata and actual File as multipart without setting a storage locator', async () => {
    const { editor, file, review, onSaved } = fixture();
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC new';
    choose(editor, file);
    review();
    await editor.save();
    const [account, body] = API.receiveAudioAsset.mock.calls[0];
    expect(account).toBe('1');
    expect(body.get('unit_id')).toBe('10');
    expect(body.get('asset[name]')).toBe('SYNTHETIC new');
    expect(body.get('file')).toBe(file);
    expect(body.has('account_id')).toBe(false);
    expect(body.get('idempotency_key')).toMatch(/^[\w-]{16,100}$/);
    expect(onSaved).toHaveBeenCalledOnce();
  });

  it('requires a nonempty file and explicit review, invalidating that review after a metadata edit', async () => {
    const { editor, file, review } = fixture();
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC new';
    choose(editor, file);
    expect(editor.canSave.value).toBe(false);
    review();
    expect(editor.canSave.value).toBe(true);
    editor.draft.value.name = 'SYNTHETIC changed';
    expect(editor.canSave.value).toBe(false);
    await editor.save();
    expect(API.receiveAudioAsset).not.toHaveBeenCalled();
  });

  it('preserves the exact uncertain submission and request key for a deliberate retry instead of creating another upload', async () => {
    const { editor, file, review, onSaved } = fixture();
    API.receiveAudioAsset.mockRejectedValueOnce({ response: { status: 503 } });
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC retry';
    choose(editor, file);
    review();
    await editor.save();
    const original = API.receiveAudioAsset.mock.calls[0][1];
    expect(editor.error.value).toBe('RECEIPT_ERROR');
    expect(editor.file.value).toBe(file);
    expect(onSaved).not.toHaveBeenCalled();
    expect(API.receiveAudioAsset).toHaveBeenCalledOnce();
    review();
    await editor.save();
    expect(API.receiveAudioAsset.mock.calls[1][1]).toBe(original);
    expect(API.receiveAudioAsset.mock.calls[1][1].get('idempotency_key')).toBe(
      original.get('idempotency_key')
    );
  });

  it('does not submit a second copy while the first native request is unresolved', async () => {
    const { editor, file, review } = fixture();
    let resolve;
    API.receiveAudioAsset.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC once';
    choose(editor, file);
    review();
    const first = editor.save();
    await editor.save();
    expect(API.receiveAudioAsset).toHaveBeenCalledOnce();
    resolve(accepted());
    await first;
  });

  it.each([0, 101])(
    'rejects a file of %i bytes before submission',
    async size => {
      const { editor, review } = fixture();
      await editor.open('upload');
      editor.draft.value.name = 'SYNTHETIC invalid';
      choose(editor, new File(['x'.repeat(size)], 'SYNTHETIC.wav'));
      review();
      expect(editor.error.value).toBe('INVALID_FILE');
      expect(editor.canSave.value).toBe(false);
      await editor.save();
      expect(API.receiveAudioAsset).not.toHaveBeenCalled();
    }
  );

  it('reuses native metadata CAS without uploading a new blob for an ordinary rename', async () => {
    const { editor, review } = fixture();
    await editor.open('edit', source);
    editor.draft.value.name = 'SYNTHETIC renamed';
    review();
    await editor.save();
    expect(API.updateAudioAsset).toHaveBeenCalledWith(
      '1',
      '44',
      expect.objectContaining({ name: 'SYNTHETIC renamed' }),
      { expected_revision: source.revision }
    );
    expect(API.receiveAudioAsset).not.toHaveBeenCalled();
    expect(API.receiveAudioVersion).not.toHaveBeenCalled();
  });

  it('pins the selected native asset and exact reviewed revision for a replacement', async () => {
    const { editor, file, review } = fixture();
    await editor.open('replace', source);
    choose(editor, file);
    review();
    await editor.save();
    const [account, asset, body] = API.receiveAudioVersion.mock.calls[0];
    expect([account, asset]).toEqual(['1', '44']);
    expect(body.get('expected_revision')).toBe(source.revision);
    expect(body.get('file')).toBe(file);
    expect(body.has('unit_id')).toBe(false);
    expect(API.receiveAudioAsset).not.toHaveBeenCalled();
  });

  it('requires a reviewed current CAS after conflict and preserves the same file and request key', async () => {
    const { editor, file, review } = fixture();
    API.receiveAudioVersion.mockRejectedValueOnce({
      response: {
        status: 409,
        data: { error: 'stale_configuration_revision' },
      },
    });
    await editor.open('replace', source);
    choose(editor, file);
    review();
    await editor.save();
    const key = API.receiveAudioVersion.mock.calls[0][2].get('idempotency_key');
    expect(editor.revision.state.conflict).toBe(true);
    expect(editor.canSave.value).toBe(false);
    await editor.revision.reload();
    editor.revision.review(true);
    review();
    await editor.save();
    expect(
      API.receiveAudioVersion.mock.calls[1][2].get('expected_revision')
    ).toBe('b'.repeat(64));
    expect(
      API.receiveAudioVersion.mock.calls[1][2].get('idempotency_key')
    ).toBe(key);
    expect(API.receiveAudioVersion.mock.calls[1][2].get('file')).toBe(file);
  });

  it.each(['accountId', 'unitId', 'folderId'])(
    'immediately blocks and then forgets private input when %s changes',
    async field => {
      const state = fixture();
      await state.editor.open('upload');
      state.editor.draft.value.name = 'SYNTHETIC old context';
      choose(state.editor, state.file);
      state.review();
      state[field].value = '99';
      expect(state.editor.canSave.value).toBe(false);
      await state.editor.save();
      await flushPromises();
      expect(state.editor.file.value).toBeNull();
      expect(state.editor.draft.value.name).toBe('');
      expect(API.receiveAudioAsset).not.toHaveBeenCalled();
    }
  );

  it('discards a late private details response after the unit has changed', async () => {
    const { editor, unitId } = fixture();
    let resolve;
    API.audioAsset.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const opened = editor.open('edit', source);
    unitId.value = '11';
    await flushPromises();
    resolve({ data: { item: source } });
    await opened;
    expect(editor.selected.value).toBeNull();
    expect(editor.draft.value.name).toBe('');
    expect(editor.dialog.value.open).not.toHaveBeenCalled();
  });

  it('forgets the file and revision when configuration eligibility is withdrawn', async () => {
    const { editor, file, review, allowed } = fixture();
    await editor.open('replace', source);
    choose(editor, file);
    review();
    allowed.value = false;
    expect(editor.canSave.value).toBe(false);
    await flushPromises();
    expect(editor.file.value).toBeNull();
    expect(editor.revision.state.expected).toBe('');
  });

  it.each([
    'institutional_audio_invalid_codec',
    'institutional_audio_unsafe_file',
    'institutional_audio_integrity_failed',
  ])(
    'allows correction after a definitive native %s rejection without losing the metadata',
    async code => {
      const { editor, file, review, onSaved } = fixture();
      API.receiveAudioAsset.mockRejectedValueOnce({
        response: { status: 422, data: { error: code } },
      });
      await editor.open('upload');
      editor.draft.value.name = 'SYNTHETIC retained metadata';
      choose(editor, file);
      review();
      await editor.save();
      expect(editor.error.value).toBe('INVALID_FILE');
      expect(editor.file.value).toBeNull();
      expect(editor.submission.value).toBeNull();
      expect(editor.draft.value.name).toBe('SYNTHETIC retained metadata');
      expect(onSaved).not.toHaveBeenCalled();
      choose(editor, file);
      review();
      await editor.save();
      expect(onSaved).toHaveBeenCalledOnce();
    }
  );

  it('retains the file after an explicit unavailable-before-persistence response and requires review before retry', async () => {
    const { editor, file, review, onSaved } = fixture();
    API.receiveAudioAsset.mockRejectedValueOnce({
      response: {
        status: 503,
        data: { error: 'institutional_audio_inspection_unavailable' },
      },
    });
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC preserved';
    choose(editor, file);
    review();
    await editor.save();
    const priorKey =
      API.receiveAudioAsset.mock.calls[0][1].get('idempotency_key');
    expect(editor.error.value).toBe('INSPECTION_UNAVAILABLE');
    expect(editor.file.value).toBe(file);
    expect(editor.submission.value).toBeNull();
    expect(editor.canSave.value).toBe(false);
    review();
    await editor.save();
    expect(API.receiveAudioAsset.mock.calls[1][1].get('idempotency_key')).toBe(
      priorKey
    );
    expect(onSaved).toHaveBeenCalledOnce();
  });
});

const synthesized = file => ({
  file,
  receipt: {
    unit_id: '10',
    state: 'ready',
    automatic_retry_allowed: false,
    request_key: 'synthetic-speech-editor-0001',
    output_sha256: 'f'.repeat(64),
    byte_size: file.size,
  },
});
const acceptedSynthesis = (changes = {}) => ({
  data: {
    ...accepted().data,
    received_version: {
      ...accepted().data.received_version,
      source_kind: 'nico_synthesis',
      ...changes,
    },
  },
});

describe('institutional speech is saved only by its current native generation receipt', () => {
  it('requires a fresh explicit review after selecting generated bytes', async () => {
    const { editor, file, review } = fixture();
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC Nico message';
    choose(editor, file);
    review();
    editor.chooseSynthesizedFile(synthesized(file));
    expect(editor.sourceKind.value).toBe('nico_synthesis');
    expect(editor.canSave.value).toBe(false);
    review();
    expect(editor.canSave.value).toBe(true);
  });

  it('saves through the scoped receipt instead of relabelling an uploaded browser file', async () => {
    const { editor, file, review, onSaved } = fixture();
    API.saveInstitutionalSpeech.mockResolvedValueOnce(acceptedSynthesis());
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC generated';
    editor.chooseSynthesizedFile(synthesized(file));
    review();
    await editor.save();
    expect(API.saveInstitutionalSpeech).toHaveBeenCalledWith(
      '1',
      'synthetic-speech-editor-0001',
      {
        unit_id: '10',
        asset: {
          name: 'SYNTHETIC generated',
          description: '',
          purpose: '',
          folder_id: '',
        },
      }
    );
    expect(API.receiveAudioAsset).not.toHaveBeenCalled();
    expect(onSaved).toHaveBeenCalledOnce();
  });

  it('does not accept a saved version whose digest differs from the heard preview', async () => {
    const { editor, file, review, onSaved } = fixture();
    API.saveInstitutionalSpeech.mockResolvedValueOnce(
      acceptedSynthesis({ sha256: 'b'.repeat(64) })
    );
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC generated';
    editor.chooseSynthesizedFile(synthesized(file));
    review();
    await editor.save();
    expect(onSaved).not.toHaveBeenCalled();
    expect(editor.error.value).toBe('RECEIPT_ERROR');
    expect(editor.file.value).toBe(file);
    expect(editor.synthesis.value.requestKey).toBe(
      'synthetic-speech-editor-0001'
    );
  });

  it('preserves the exact generation and metadata for an uncertain-save retry', async () => {
    const { editor, file, review, onSaved } = fixture();
    API.saveInstitutionalSpeech.mockRejectedValueOnce(
      new Error('SYNTHETIC lost save receipt')
    );
    await editor.open('upload');
    editor.draft.value.name = 'SYNTHETIC retained';
    editor.chooseSynthesizedFile(synthesized(file));
    review();
    await editor.save();
    const submitted = API.saveInstitutionalSpeech.mock.calls[0][2];
    editor.draft.value.name = 'SYNTHETIC changed after uncertainty';
    editor.chooseCapturedFile(
      new File(['SYNTHETIC other'], 'other.wav', { type: 'audio/wav' })
    );
    API.saveInstitutionalSpeech.mockResolvedValueOnce(acceptedSynthesis());
    review();
    await editor.save();
    expect(API.saveInstitutionalSpeech.mock.calls[1]).toEqual([
      '1',
      'synthetic-speech-editor-0001',
      submitted,
    ]);
    expect(editor.sourceKind.value).toBe('user_upload');
    expect(onSaved).toHaveBeenCalledOnce();
  });

  it('uses the current native revision when appending generated audio to an existing asset', async () => {
    const { editor, file, review } = fixture();
    API.saveInstitutionalSpeech.mockResolvedValueOnce(
      acceptedSynthesis({ number: 2 })
    );
    await editor.open('replace', source);
    editor.chooseSynthesizedFile(synthesized(file));
    review();
    await editor.save();
    expect(API.saveInstitutionalSpeech).toHaveBeenCalledWith(
      '1',
      'synthetic-speech-editor-0001',
      {
        unit_id: '10',
        asset_id: '44',
        expected_revision: 'a'.repeat(64),
      }
    );
    expect(API.receiveAudioVersion).not.toHaveBeenCalled();
  });

  it('discards the private synthesis selection when native scope changes', async () => {
    const { editor, file, unitId } = fixture();
    await editor.open('upload');
    editor.chooseSynthesizedFile(synthesized(file));
    unitId.value = '11';
    await flushPromises();
    expect(editor.synthesis.value).toBeNull();
    expect(editor.file.value).toBeNull();
    expect(editor.sourceKind.value).toBe('user_upload');
  });

  it('does not accept a ready-looking receipt for another unit', async () => {
    const { editor, file } = fixture();
    await editor.open('upload');
    const forged = synthesized(file);
    forged.receipt.unit_id = '11';
    editor.chooseSynthesizedFile(forged);
    expect(editor.synthesis.value).toBeNull();
    expect(editor.file.value).toBeNull();
  });
});

it('preserves a rejected replacement draft and reports a retired catalogue source without an uncertain replay', async () => {
  const { editor, file, review, onSaved } = fixture();
  await editor.open('replace', source);
  choose(editor, file);
  review();
  API.receiveAudioVersion.mockRejectedValueOnce({
    response: { status: 409, data: { error: 'institutional_audio_retired' } },
  });
  await editor.save();
  expect(editor.error.value).toBe('SOURCE_RETIRED');
  expect(editor.submission.value).toBeNull();
  expect(editor.file.value).toBe(file);
  expect(editor.draft.value.name).toBe(source.name);
  expect(editor.canSave.value).toBe(false);
  expect(onSaved).not.toHaveBeenCalled();
  await editor.save();
  expect(API.receiveAudioVersion).toHaveBeenCalledOnce();
});
