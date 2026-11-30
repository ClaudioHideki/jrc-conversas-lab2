<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import API, { validInternalShare } from '../helpers/recordingInternalShareApi';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  recordingId: { type: [String, Number], required: true },
  callSessionId: { type: String, required: true },
  authorized: Boolean,
});
const emit = defineEmits(['denied']);
const { t } = useI18n();
const user = useMapGetter('getCurrentUser');
const actorScope = computed(() =>
  JSON.stringify([
    user.value?.id,
    user.value?.type,
    accountMembershipAccess(
      user.value?.accounts?.find(
        row => String(row.id) === String(props.accountId)
      )
    ),
  ])
);
const link = ref('');
const field = ref(null);
const loading = ref(false);
const copying = ref(false);
const copied = ref(false);
const copyFailed = ref(false);
const error = ref('');
let requestId;
let generation = 0;
const labels = computed(() => ({
  ERROR: t('RECORDING_INTERNAL_SHARE.ERROR'),
  UNCERTAIN: t('RECORDING_INTERNAL_SHARE.UNCERTAIN'),
  CONFLICT: t('RECORDING_INTERNAL_SHARE.CONFLICT'),
}));
const clear = () => {
  generation += 1;
  link.value = '';
  requestId = undefined;
  loading.value = false;
  copying.value = false;
  copied.value = false;
  copyFailed.value = false;
  error.value = '';
};
const prepare = async () => {
  if (
    !props.authorized ||
    loading.value ||
    link.value ||
    error.value === 'CONFLICT'
  )
    return;
  const current = generation;
  loading.value = true;
  error.value = '';
  try {
    requestId ||= crypto.randomUUID();
    const { data } = await API.prepare(
      props.accountId,
      props.recordingId,
      props.callSessionId,
      requestId
    );
    if (current !== generation) return;
    if (
      !validInternalShare(
        data,
        props.accountId,
        props.recordingId,
        props.callSessionId,
        requestId
      )
    )
      throw new Error('Invalid native internal share receipt');
    link.value = `${window.location.origin}${data.path}`;
  } catch (failure) {
    if (current !== generation) return;
    const status = failure?.response?.status;
    if ([401, 403, 404].includes(status)) {
      clear();
      emit('denied');
    } else if (status === 409) error.value = 'CONFLICT';
    else if (!status || status === 408 || status >= 500)
      error.value = 'UNCERTAIN';
    else error.value = 'ERROR';
  } finally {
    if (current === generation) loading.value = false;
  }
};
const selectLink = () => {
  if (!props.authorized || !link.value) return;
  field.value?.focus();
  field.value?.select();
};
const copy = async () => {
  if (!props.authorized || !link.value || copying.value) return;
  const current = generation;
  copying.value = true;
  copied.value = false;
  copyFailed.value = false;
  try {
    await navigator.clipboard.writeText(link.value);
    if (current === generation) copied.value = true;
  } catch {
    if (current === generation) {
      copyFailed.value = true;
      selectLink();
    }
  } finally {
    if (current === generation) copying.value = false;
  }
};
watch(
  () => [
    props.accountId,
    props.recordingId,
    props.callSessionId,
    props.authorized,
    actorScope.value,
  ],
  clear,
  { flush: 'sync' }
);
onBeforeUnmount(clear);
</script>

<template>
  <div class="min-w-0">
    <section
      v-if="authorized"
      class="min-w-0 space-y-3 rounded-xl border border-n-weak p-3 text-sm text-n-slate-12"
      data-recording-internal-share
    >
      <h3 class="font-semibold">{{ t('RECORDING_INTERNAL_SHARE.TITLE') }}</h3>
      <p class="text-n-slate-11">
        {{ t('RECORDING_INTERNAL_SHARE.DESCRIPTION') }}
      </p>
      <p v-if="error" role="alert" class="text-n-ruby-11">
        {{ labels[error] }}
      </p>
      <button
        v-if="!link"
        type="button"
        :disabled="loading || error === 'CONFLICT'"
        class="rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11 disabled:opacity-40"
        data-recording-share-prepare
        @click="prepare"
      >
        {{
          loading
            ? t('RECORDING_INTERNAL_SHARE.PREPARING')
            : t('RECORDING_INTERNAL_SHARE.PREPARE')
        }}
      </button>
      <template v-else>
        <p role="status" class="text-n-teal-11">
          {{ t('RECORDING_INTERNAL_SHARE.PREPARED') }}
        </p>
        <label class="grid min-w-0 gap-1">
          <span>{{ t('RECORDING_INTERNAL_SHARE.LINK') }}</span>
          <input
            ref="field"
            :value="link"
            readonly
            class="w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2 text-n-slate-12"
            data-recording-share-link
            @focus="$event.target.select()"
          />
        </label>
        <div class="flex flex-wrap gap-2">
          <button
            type="button"
            :disabled="copying"
            class="rounded-lg bg-n-brand px-3 py-2 text-white disabled:opacity-40"
            data-recording-share-copy
            @click="copy"
          >
            {{ t('RECORDING_INTERNAL_SHARE.COPY') }}
          </button>
          <button
            type="button"
            class="rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11"
            data-recording-share-select
            @click="selectLink"
          >
            {{ t('RECORDING_INTERNAL_SHARE.SELECT') }}
          </button>
        </div>
        <p v-if="copied" role="status">
          {{ t('RECORDING_INTERNAL_SHARE.COPIED') }}
        </p>
        <p v-if="copyFailed" role="status" class="text-n-amber-11">
          {{ t('RECORDING_INTERNAL_SHARE.COPY_FAILED') }}
        </p>
      </template>
    </section>
  </div>
</template>
