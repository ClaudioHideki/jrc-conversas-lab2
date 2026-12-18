import { computed, onBeforeUnmount, ref, shallowRef, watch } from 'vue';
import API from 'dashboard/api/jrcContactCenter';

const inputIdentity = value =>
  JSON.stringify(
    Object.keys(value)
      .sort()
      .map(key => [key, value[key]])
  );
const isHash = value =>
  typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);

export const useAudioSynthesisDraft = ({
  accountId,
  unitId,
  contextKey,
  disabled,
  maxBytes,
  onSelected,
  onDiscard,
  onBusy,
  onDenied,
}) => {
  const configuration = shallowRef(null);
  const receipt = shallowRef(null);
  const text = ref('');
  const voice = ref('');
  const speed = ref(1);
  const instructions = ref('');
  const state = ref('idle');
  const error = ref('');
  const busy = ref(false);
  const previewUrl = ref('');
  const newAttemptReviewed = ref(false);
  let sequence = 0;
  let requestKey = '';
  let requestInput = '';
  let requestScope = null;
  let readController;
  const scope = () =>
    JSON.stringify([
      String(accountId.value),
      String(unitId.value),
      contextKey.value,
    ]);
  const parameters = computed(() => ({
    text: text.value,
    voice: voice.value,
    speed: Number(speed.value),
    ...(configuration.value?.instructions_supported && instructions.value
      ? { instructions: instructions.value }
      : {}),
  }));
  const currentInput = computed(() => inputIdentity(parameters.value));
  const validInput = computed(() =>
    Boolean(
      configuration.value &&
        text.value.trim() &&
        !text.value.includes('\u0000') &&
        Array.from(text.value).length <=
          configuration.value.maximum_characters &&
        configuration.value.voices.includes(voice.value) &&
        Number.isFinite(Number(speed.value)) &&
        Number(speed.value) >= configuration.value.speed_minimum &&
        Number(speed.value) <= configuration.value.speed_maximum &&
        (!parameters.value.instructions ||
          (instructions.value.trim() &&
            !instructions.value.includes('\u0000') &&
            Array.from(instructions.value).length <=
              configuration.value.maximum_characters))
    )
  );
  const uncertain = computed(() =>
    ['unknown', 'processing', 'uncertain'].includes(state.value)
  );
  const canGenerate = computed(() =>
    Boolean(
      !disabled.value &&
        !busy.value &&
        validInput.value &&
        (!requestKey ||
          ['ready', 'failed', 'uncertain'].includes(state.value)) &&
        (!uncertain.value || newAttemptReviewed.value)
    )
  );
  const setBusy = value => {
    busy.value = value;
    onBusy(value);
  };
  const discardPreview = () => {
    if (previewUrl.value) URL.revokeObjectURL(previewUrl.value);
    previewUrl.value = '';
    onDiscard();
  };
  const active = (version, origin) =>
    version === sequence && origin === scope() && !disabled.value;
  const denyOrError = (failure, fallback) => {
    if ([401, 403, 404].includes(failure?.response?.status)) onDenied();
    else error.value = fallback;
  };
  const checked = (response, key) => {
    const value = response.data?.item;
    if (
      String(response.data?.account_id) !== String(accountId.value) ||
      value?.unit_id !== String(unitId.value) ||
      value?.request_key !== key ||
      value?.automatic_retry_allowed !== false ||
      ![
        'processing',
        'ready',
        'failed',
        'uncertain',
        'saved',
        'cancelled',
      ].includes(value?.state)
    )
      throw new Error('Invalid institutional speech receipt');
    return value;
  };
  const configure = async () => {
    sequence += 1;
    const version = sequence;
    const origin = scope();
    readController?.abort();
    readController = new AbortController();
    configuration.value = null;
    error.value = '';
    setBusy(true);
    try {
      const response = await API.institutionalSpeechConfiguration(
        accountId.value,
        unitId.value,
        readController.signal
      );
      if (!active(version, origin)) return;
      const value = response.data?.item;
      if (
        String(response.data?.account_id) !== String(accountId.value) ||
        value?.unit_id !== String(unitId.value) ||
        value?.adapter !== 'openai_speech_v1' ||
        !Array.isArray(value?.voices) ||
        !value.voices.length ||
        value.voices.some(
          item => typeof item !== 'string' || !item || item.length > 64
        ) ||
        new Set(value.voices).size !== value.voices.length ||
        !Number.isSafeInteger(value.maximum_characters) ||
        value.maximum_characters < 1 ||
        value.maximum_characters > 4096 ||
        !Number.isFinite(value.speed_minimum) ||
        !Number.isFinite(value.speed_maximum) ||
        value.speed_minimum > 1 ||
        value.speed_maximum < 1 ||
        typeof value.instructions_supported !== 'boolean' ||
        typeof value.model !== 'string' ||
        typeof value.provider_id !== 'string'
      )
        throw new Error('Invalid institutional speech configuration');
      configuration.value = Object.freeze({
        ...value,
        voices: Object.freeze([...value.voices]),
      });
      if (!value.voices.includes(voice.value)) voice.value = '';
    } catch (failure) {
      if (active(version, origin)) denyOrError(failure, 'CONFIGURATION_ERROR');
    } finally {
      if (version === sequence) setBusy(false);
    }
  };
  const preview = async (value, version, origin) => {
    if (
      value.state !== 'ready' ||
      !isHash(value.output_sha256) ||
      !Number.isSafeInteger(value.byte_size) ||
      value.byte_size < 1 ||
      value.byte_size > maxBytes.value ||
      value.content_type !== 'audio/wav' ||
      inputIdentity(value.input_parameters || {}) !== requestInput
    )
      throw new Error('Invalid institutional speech output');
    readController?.abort();
    readController = new AbortController();
    const response = await API.institutionalSpeechPreview(
      requestScope.account,
      requestScope.unit,
      value.request_key,
      readController.signal
    );
    if (!active(version, origin) || currentInput.value !== requestInput) return;
    const blob = response.data;
    if (
      !(blob instanceof Blob) ||
      blob.size !== value.byte_size ||
      blob.type !== 'audio/wav'
    )
      throw new Error('Invalid institutional speech bytes');
    const bytes = await blob.arrayBuffer();
    const digest = await crypto.subtle.digest('SHA-256', bytes);
    const checksum = Array.from(new Uint8Array(digest))
      .map(byte => byte.toString(16).padStart(2, '0'))
      .join('');
    if (checksum !== value.output_sha256)
      throw new Error('Invalid institutional speech checksum');
    if (!active(version, origin) || currentInput.value !== requestInput) return;
    discardPreview();
    const file = new File([bytes], 'nico-message.wav', { type: 'audio/wav' });
    previewUrl.value = URL.createObjectURL(file);
    onSelected({ file, receipt: value });
  };
  const receive = async (response, version, origin) => {
    const value = checked(response, requestKey);
    receipt.value = value;
    state.value = value.state;
    if (value.state === 'ready') await preview(value, version, origin);
    else if (['failed', 'uncertain'].includes(value.state))
      error.value = 'GENERATION_ERROR';
  };
  const discardRequest = async (version, origin) => {
    if (!requestKey || !requestScope) return;
    const key = requestKey;
    const previous = requestScope;
    const response = await API.cancelInstitutionalSpeech(
      previous.account,
      previous.unit,
      key
    );
    if (!active(version, origin)) return;
    const value = checked(response, key);
    if (value.state !== 'cancelled')
      throw new Error('Cancellation was not confirmed');
    requestKey = '';
    requestScope = null;
    receipt.value = null;
    state.value = 'idle';
    newAttemptReviewed.value = false;
    discardPreview();
  };
  const generate = async () => {
    if (!canGenerate.value) return;
    const version = sequence;
    const origin = scope();
    const input = { ...parameters.value };
    setBusy(true);
    error.value = '';
    discardPreview();
    try {
      await discardRequest(version, origin);
      if (!active(version, origin)) return;
      requestKey = crypto.randomUUID();
      requestInput = inputIdentity(input);
      requestScope = { account: accountId.value, unit: unitId.value };
      state.value = 'processing';
      const response = await API.generateInstitutionalSpeech(
        requestScope.account,
        requestScope.unit,
        requestKey,
        input
      );
      if (active(version, origin)) await receive(response, version, origin);
    } catch (failure) {
      if (active(version, origin)) {
        // The typed input validator runs before the durable claim and provider I/O.
        const rejectedInput =
          failure?.response?.status === 422 &&
          failure?.response?.data?.error === 'speech_input_invalid';
        if (rejectedInput) {
          requestKey = '';
          requestScope = null;
          state.value = 'idle';
          error.value = 'INPUT_REJECTED';
        } else {
          if (state.value === 'processing') state.value = 'unknown';
          denyOrError(
            failure,
            requestKey ? 'RECOVER_REQUIRED' : 'GENERATION_ERROR'
          );
        }
      }
    } finally {
      if (version === sequence) setBusy(false);
    }
  };
  const recover = async () => {
    if (!requestKey || busy.value || disabled.value) return;
    const version = sequence;
    const origin = scope();
    setBusy(true);
    error.value = '';
    try {
      const response = await API.institutionalSpeechRequest(
        requestScope.account,
        requestScope.unit,
        requestKey
      );
      if (active(version, origin)) await receive(response, version, origin);
    } catch (failure) {
      if (active(version, origin)) denyOrError(failure, 'RECOVER_REQUIRED');
    } finally {
      if (version === sequence) setBusy(false);
    }
  };
  const cancel = async () => {
    if (busy.value || disabled.value) return false;
    const version = sequence;
    const origin = scope();
    setBusy(true);
    error.value = '';
    try {
      await discardRequest(version, origin);
      return active(version, origin);
    } catch (failure) {
      if (active(version, origin)) denyOrError(failure, 'CANCEL_ERROR');
      return false;
    } finally {
      if (version === sequence) setBusy(false);
    }
  };
  const clear = () => {
    sequence += 1;
    readController?.abort();
    discardPreview();
    const previous = requestScope;
    const key = requestKey;
    requestKey = '';
    requestScope = null;
    receipt.value = null;
    configuration.value = null;
    state.value = 'idle';
    text.value = '';
    voice.value = '';
    speed.value = 1;
    instructions.value = '';
    newAttemptReviewed.value = false;
    setBusy(false);
    if (previous && key)
      API.cancelInstitutionalSpeech(previous.account, previous.unit, key).catch(
        () => {}
      );
  };
  watch(
    currentInput,
    () => {
      discardPreview();
      newAttemptReviewed.value = false;
    },
    { flush: 'sync' }
  );
  watch([accountId, unitId, contextKey], () => {
    clear();
    configure();
  });
  watch(
    disabled,
    value => {
      if (value) discardPreview();
    },
    { flush: 'sync' }
  );
  onBeforeUnmount(clear);
  return {
    configuration,
    receipt,
    text,
    voice,
    speed,
    instructions,
    state,
    error,
    busy,
    previewUrl,
    newAttemptReviewed,
    parameters,
    validInput,
    uncertain,
    canGenerate,
    configure,
    generate,
    recover,
    cancel,
    previewFailed: () => {
      discardPreview();
      error.value = 'PREVIEW_ERROR';
    },
  };
};
