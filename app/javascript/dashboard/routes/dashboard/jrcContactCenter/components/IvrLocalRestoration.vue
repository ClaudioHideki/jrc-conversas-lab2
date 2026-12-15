<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import API from 'dashboard/api/jrcContactCenter';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  draftId: { type: [String, Number], required: true },
  sourceRevision: { type: Number, required: true },
});
const emit = defineEmits(['cancel', 'busy', 'restored']);
const { t } = useI18n();
const user = useMapGetter('getCurrentUser');
const identity = computed(() =>
  JSON.stringify([props, user.value?.id, user.value?.accounts])
);
const labels = computed(() => ({
  TITLE: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.TITLE'),
  HELP: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.HELP'),
  CURRENT: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.CURRENT'),
  SOURCE: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.SOURCE'),
  JUSTIFICATION: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.JUSTIFICATION'),
  CONFIRM: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.CONFIRM'),
  SAVE: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.SAVE'),
  CANCEL: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.CANCEL'),
  RELOAD: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.RELOAD'),
  UNCERTAIN: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.UNCERTAIN'),
  RETRY: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.RETRY'),
  ERROR: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.ERROR'),
  STALE: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.STALE'),
  DENIED: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.DENIED'),
  LOADING: t('JRC_CONTACT_CENTER.IVR_LOCAL_RESTORATION.LOADING'),
}));
const current = ref(null);
const source = ref(null);
const reason = ref('');
const confirmed = ref(false);
const busy = ref(false);
const uncertain = ref(false);
const error = ref('');
let generation = 0;
let pending = null;
const token = value =>
  typeof value === 'string' && /^[0-9a-f]{64}$/.test(value);
const sameAccount = body =>
  String(body?.account_id) === String(props.accountId);
const clear = () => {
  generation += 1;
  current.value = null;
  source.value = null;
  reason.value = '';
  confirmed.value = false;
  busy.value = false;
  uncertain.value = false;
  error.value = '';
  pending = null;
  emit('busy', false);
};
const matches = (body, revision) =>
  sameAccount(body) &&
  String(body.item?.id) === String(props.draftId) &&
  Number.isSafeInteger(body.item.revision) &&
  (!revision || body.item.revision === revision) &&
  token(body.item.integrity_sha256) &&
  body.item.local_only === true &&
  body.item.provider_applied === false &&
  body.item.definition !== null &&
  typeof body.item.definition === 'object' &&
  !Array.isArray(body.item.definition);
const load = async (preserveReason = false) => {
  const ownReason = preserveReason ? reason.value : '';
  clear();
  reason.value = ownReason;
  const epoch = generation;
  busy.value = true;
  emit('busy', true);
  try {
    const [head, old] = await Promise.all([
      API.configurationRecord(props.accountId, 'ivr_drafts', props.draftId),
      API.ivrVersion(props.accountId, props.draftId, props.sourceRevision),
    ]);
    if (epoch !== generation) return;
    if (
      !matches(head.data) ||
      !matches(old.data, props.sourceRevision) ||
      old.data.item.revision >= head.data.item.revision ||
      String(old.data.item.unit_id) !== String(head.data.item.unit_id)
    )
      throw new Error('Native restoration versions do not match');
    current.value = head.data.item;
    source.value = old.data.item;
  } catch (failure) {
    if (epoch === generation)
      error.value = [401, 403, 404].includes(failure?.response?.status)
        ? 'DENIED'
        : 'ERROR';
  } finally {
    if (epoch === generation) {
      busy.value = false;
      emit('busy', false);
    }
  }
};
const json = value => JSON.stringify(value, null, 2);
const canSave = computed(() =>
  Boolean(
    current.value &&
      source.value &&
      confirmed.value &&
      !busy.value &&
      !uncertain.value &&
      reason.value.trim().length > 0 &&
      reason.value.trim().length <= 2000
  )
);
const validReceipt = body => {
  const item = body?.item;
  const proof = body?.local_restoration;
  return (
    sameAccount(body) &&
    String(item?.id) === String(props.draftId) &&
    item.revision === pending.expected_revision + 1 &&
    token(item.integrity_sha256) &&
    item.local_only === true &&
    item.provider_applied === false &&
    item.status === 'draft' &&
    Number.isSafeInteger(body.latest_revision) &&
    body.latest_revision >= item.revision &&
    typeof body.replayed === 'boolean' &&
    proof?.schema_version === 1 &&
    proof.local_only === true &&
    proof.provider_applied === false &&
    typeof proof.source_version_id === 'string' &&
    /^[1-9][0-9]{0,18}$/.test(proof.source_version_id) &&
    proof.source_revision === pending.source_revision &&
    proof.source_sha256 === pending.source_sha256 &&
    proof.base_revision === pending.expected_revision &&
    proof.request_id === pending.request_id &&
    proof.justification === pending.justification
  );
};
const save = async (retry = false) => {
  if (busy.value || (retry ? !uncertain.value || !pending : !canSave.value))
    return;
  const epoch = generation;
  if (!retry)
    pending = {
      expected_revision: current.value.revision,
      source_revision: source.value.revision,
      source_sha256: source.value.integrity_sha256,
      justification: reason.value.trim(),
      request_id: crypto.randomUUID(),
    };
  busy.value = true;
  error.value = '';
  emit('busy', true);
  try {
    const response = await API.restoreLocalIvrVersion(
      props.accountId,
      props.draftId,
      pending
    );
    if (epoch !== generation) return;
    if (
      !validReceipt(response.data) ||
      response.status !== (response.data.replayed ? 200 : 201)
    )
      throw new Error('Unconfirmed native restoration receipt');
    uncertain.value = false;
    emit('restored', response.data);
  } catch (failure) {
    if (epoch !== generation) return;
    const status = failure?.response?.status;
    if ([401, 403, 404].includes(status)) {
      clear();
      error.value = 'DENIED';
    } else if (status === 409 || status === 422) {
      current.value = null;
      source.value = null;
      confirmed.value = false;
      pending = null;
      uncertain.value = false;
      error.value = status === 409 ? 'STALE' : 'ERROR';
    } else {
      uncertain.value = true;
      error.value = 'UNCERTAIN';
    }
  } finally {
    if (epoch === generation) {
      busy.value = false;
      emit('busy', uncertain.value);
    }
  }
};
watch(identity, () => load(), { immediate: true, flush: 'sync' });
onBeforeUnmount(clear);
</script>

<template>
  <section class="min-w-0 space-y-3" data-ivr-local-restoration>
    <h3 class="font-semibold">{{ labels.TITLE }}</h3>
    <p class="text-sm text-n-slate-11">{{ labels.HELP }}</p>
    <p v-if="busy" role="status">{{ labels.LOADING }}</p>
    <p v-if="error" role="alert">{{ labels[error] }}</p>
    <template v-if="current && source">
      <div class="grid min-w-0 gap-3 sm:grid-cols-2">
        <section class="min-w-0">
          <h4 class="font-medium">{{ labels.CURRENT }}</h4>
          <p class="break-words">{{ current.name }}</p>
          <div class="max-h-64 min-w-0 overflow-auto break-words text-xs">
            <pre class="whitespace-pre-wrap">{{
              json(current.definition)
            }}</pre>
          </div>
        </section>
        <section class="min-w-0">
          <h4 class="font-medium">{{ labels.SOURCE }}</h4>
          <p class="break-words">{{ source.name }}</p>
          <div class="max-h-64 min-w-0 overflow-auto break-words text-xs">
            <pre class="whitespace-pre-wrap">{{ json(source.definition) }}</pre>
          </div>
        </section>
      </div>
      <label class="block text-sm">
        {{ labels.JUSTIFICATION }}
        <textarea
          v-model="reason"
          maxlength="2000"
          rows="3"
          :disabled="busy || uncertain"
          class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
          data-ivr-restore-reason
        />
      </label>
      <label class="flex min-w-0 gap-2 text-sm">
        <input
          v-model="confirmed"
          type="checkbox"
          :disabled="busy || uncertain"
          data-ivr-restore-confirm
        />
        <span class="break-words">{{ labels.CONFIRM }}</span>
      </label>
      <Button
        type="button"
        :label="labels.SAVE"
        :disabled="!canSave"
        data-ivr-restore-save
        @click="save()"
      />
    </template>
    <div class="flex flex-wrap gap-2">
      <Button
        v-if="uncertain"
        type="button"
        :label="labels.RETRY"
        :disabled="busy"
        data-ivr-restore-retry
        @click="save(true)"
      />
      <Button
        v-else-if="error !== 'DENIED'"
        type="button"
        variant="faded"
        :label="labels.RELOAD"
        :disabled="busy"
        @click="load(true)"
      />
      <Button
        type="button"
        variant="ghost"
        :label="labels.CANCEL"
        :disabled="busy || uncertain"
        @click="emit('cancel')"
      />
    </div>
  </section>
</template>
