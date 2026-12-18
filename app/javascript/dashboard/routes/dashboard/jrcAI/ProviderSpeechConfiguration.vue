<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import jrcAiAPI from 'dashboard/api/jrcAi';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  provider: { type: Object, required: true },
});
const emit = defineEmits(['close', 'saved']);
const { t } = useI18n();
const dialog = ref(null);
let alive = true;
const owner = String(props.accountId);
const providerId = String(props.provider.id);
const current = ref(props.provider);
const enabled = ref(
  props.provider.settings?.institutional_speech?.enabled === true
);
const model = ref(props.provider.settings?.institutional_speech?.model || '');
const reviewed = ref(false);
const busy = ref(false);
const error = ref('');
const errorMessages = computed(() => ({
  CONFLICT: t('JRC_CONTACT_CENTER_SPEECH.CONFLICT'),
  SAVE_FAILED: t('JRC_CONTACT_CENTER_SPEECH.SAVE_FAILED'),
  RELOAD_FAILED: t('JRC_CONTACT_CENTER_SPEECH.RELOAD_FAILED'),
}));
const conflict = ref(false);
const capabilities = computed(() => current.value.speech_capabilities || {});
const valid = computed(() => {
  if (conflict.value || !reviewed.value || busy.value) return false;
  if (!enabled.value) return true;
  return (
    capabilities.value.configuration_available === true &&
    capabilities.value.models?.some(item => item.id === model.value)
  );
});
const sameContext = () =>
  alive &&
  owner === String(props.accountId) &&
  providerId === String(props.provider.id);
const save = async () => {
  if (!valid.value || !sameContext()) return;
  busy.value = true;
  error.value = '';
  try {
    const response = await jrcAiAPI.configureSpeech(
      providerId,
      {
        speech: {
          enabled: enabled.value,
          model: enabled.value ? model.value : null,
        },
        expected_revision: capabilities.value.revision,
      },
      owner
    );
    if (sameContext()) emit('saved', response.data);
  } catch (failure) {
    if (!sameContext()) return;
    conflict.value = failure?.response?.status === 409;
    error.value = conflict.value ? 'CONFLICT' : 'SAVE_FAILED';
  } finally {
    if (sameContext()) busy.value = false;
  }
};
const reload = async () => {
  if (busy.value || !sameContext()) return;
  busy.value = true;
  error.value = '';
  try {
    const response = await jrcAiAPI.provider(providerId, owner);
    if (!sameContext()) return;
    current.value = response.data;
    enabled.value =
      response.data.settings?.institutional_speech?.enabled === true;
    model.value = response.data.settings?.institutional_speech?.model || '';
    reviewed.value = false;
    conflict.value = false;
  } catch {
    if (sameContext()) error.value = 'RELOAD_FAILED';
  } finally {
    if (sameContext()) busy.value = false;
  }
};
watch([enabled, model], () => {
  reviewed.value = false;
});
watch(
  () => [props.accountId, props.provider.id],
  () => emit('close')
);
onBeforeUnmount(() => {
  alive = false;
});
onMounted(() => dialog.value.open());
</script>

<template>
  <Dialog
    ref="dialog"
    :title="t('JRC_CONTACT_CENTER_SPEECH.TITLE')"
    width="xl"
    :show-confirm-button="false"
    :show-cancel-button="false"
    :use-form="false"
    :dismissible="!busy"
    :close-on-click-outside="false"
    @close="emit('close')"
  >
    <form
      class="min-w-0 space-y-4 text-sm text-n-slate-12"
      @submit.prevent="save"
    >
      <p class="break-words font-semibold">{{ current.name }}</p>
      <p class="text-n-slate-11">{{ t('JRC_CONTACT_CENTER_SPEECH.SCOPE') }}</p>
      <p
        v-if="!capabilities.configuration_available"
        role="status"
        class="rounded-lg bg-n-amber-2 p-3 text-n-amber-11"
      >
        {{ t('JRC_CONTACT_CENTER_SPEECH.UNAVAILABLE') }}
      </p>
      <p
        v-if="error"
        role="alert"
        class="rounded-lg bg-n-ruby-2 p-3 text-n-ruby-11"
      >
        {{ errorMessages[error] || '' }}
      </p>
      <fieldset :disabled="busy || conflict" class="min-w-0 space-y-3">
        <label class="flex items-start gap-2">
          <input
            v-model="enabled"
            type="checkbox"
            :disabled="!capabilities.configuration_available && !enabled"
            data-speech-enabled
          />
          {{ t('JRC_CONTACT_CENTER_SPEECH.ENABLED') }}
        </label>
        <label class="block min-w-0">
          {{ t('JRC_CONTACT_CENTER_SPEECH.MODEL') }}
          <select
            v-model="model"
            :disabled="!enabled || !capabilities.configuration_available"
            class="mt-1 w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
            data-speech-model
          >
            <option value="">
              {{ t('JRC_CONTACT_CENTER_SPEECH.SELECT_MODEL') }}
            </option>
            <option
              v-for="item in capabilities.models || []"
              :key="item.id"
              :value="item.id"
            >
              {{ item.id }}
            </option>
          </select>
        </label>
        <p class="text-xs text-n-slate-11">
          {{
            t('JRC_CONTACT_CENTER_SPEECH.SUPPORTED_UNTIL', {
              date: capabilities.supported_until || '',
            })
          }}
        </p>
        <label class="flex items-start gap-2">
          <input v-model="reviewed" type="checkbox" data-speech-reviewed />
          {{ t('JRC_CONTACT_CENTER_SPEECH.REVIEW') }}
        </label>
      </fieldset>
      <p class="text-xs text-n-slate-11">
        {{ t('JRC_CONTACT_CENTER_SPEECH.NO_EXTERNAL_TEST') }}
      </p>
      <div class="flex flex-wrap justify-end gap-2">
        <button
          v-if="conflict"
          type="button"
          :disabled="busy"
          class="rounded-lg border border-n-weak px-3 py-2"
          data-speech-reload
          @click="reload"
        >
          {{ t('JRC_CONTACT_CENTER_SPEECH.RELOAD') }}
        </button>
        <button
          type="button"
          :disabled="busy"
          class="rounded-lg border border-n-weak px-3 py-2"
          data-speech-cancel
          @click="emit('close')"
        >
          {{ t('JRC_CONTACT_CENTER_SPEECH.CANCEL') }}
        </button>
        <button
          type="submit"
          :disabled="!valid"
          class="rounded-lg bg-n-brand px-3 py-2 text-white disabled:bg-n-slate-3 disabled:text-n-slate-11"
          data-speech-save
        >
          {{ t('JRC_CONTACT_CENTER_SPEECH.SAVE') }}
        </button>
      </div>
    </form>
  </Dialog>
</template>
