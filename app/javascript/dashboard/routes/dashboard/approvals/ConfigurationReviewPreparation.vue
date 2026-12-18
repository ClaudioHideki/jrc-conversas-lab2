<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import API from 'dashboard/api/jrcContactCenter';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  accountId: { type: [Number, String], required: true },
  memberId: { type: [Number, String], required: true },
  resourceId: { type: [Number, String], required: true },
  resourceKey: { type: String, required: true },
  authority: { type: String, required: true },
});
const emit = defineEmits(['ready']);
const { t } = useI18n();
const user = useMapGetter('getCurrentUser');
const membership = computed(() =>
  user.value?.accounts?.find(row => String(row.id) === String(props.accountId))
);
const identity = computed(() =>
  JSON.stringify([props, user.value?.id, membership.value])
);
const preview = ref(null);
const auditId = ref(null);
const reason = ref('');
const confirmed = ref(false);
const ready = ref(false);
const busy = ref(false);
const error = ref('');
let generation = 0;
let controller = null;
let pending = null;
const notify = (value, reviewId = null) => {
  ready.value = value;
  emit('ready', {
    ready: value,
    reviewId,
    accountId: props.accountId,
    memberId: props.memberId,
    resourceId: props.resourceId,
    resourceKey: props.resourceKey,
    authority: props.authority,
  });
};
const clear = () => {
  generation += 1;
  controller?.abort();
  controller = null;
  preview.value = null;
  auditId.value = null;
  reason.value = '';
  confirmed.value = false;
  busy.value = false;
  error.value = '';
  pending = null;
  notify(false);
};
const matchesAccount = value => String(value) === String(props.accountId);
const fail = failure => {
  const status =
    failure?.code === 'configuration_review_stale'
      ? 409
      : failure?.response?.status;
  error.value = status === 409 ? 'stale' : 'error';
  notify(false);
  if ([401, 403, 404, 409].includes(status)) {
    preview.value = null;
    confirmed.value = false;
  }
  if ([401, 403, 404].includes(status)) {
    reason.value = '';
    pending = null;
  }
};
const validPreview = (body, audit) => {
  const value = body?.item;
  const type =
    props.resourceKey === 'contact_center.unit_configuration'
      ? 'JrcContactCenter::Unit'
      : 'JrcContactCenter::Queue';
  return (
    matchesAccount(body?.account_id) &&
    value?.native_resource_type === type &&
    String(value.resource_id) === String(props.resourceId) &&
    value.audit_event_id === audit.id &&
    value.audit_sha256 === audit.audit_sha256 &&
    /^[0-9a-f]{64}$/.test(value.expected_context) &&
    value.provider_applied === false &&
    value.impact?.provider_state === 'not_verified' &&
    value.impact?.provider_applied === false &&
    [
      'queues',
      'configured_memberships',
      'team_queue_links',
      'local_ivrs_in_unit',
    ].every(
      key => Number.isSafeInteger(value.impact[key]) && value.impact[key] >= 0
    ) &&
    Array.isArray(value.comparison) &&
    value.comparison.length === 2 &&
    value.comparison.every(
      item =>
        item === null || (typeof item === 'object' && !Array.isArray(item))
    )
  );
};
const load = async () => {
  const draft = reason.value;
  clear();
  reason.value = draft;
  if (!membership.value || !props.resourceId) return;
  const current = generation;
  controller = new AbortController();
  busy.value = true;
  try {
    const result = await API.configurationAudits(props.accountId, {
      resource_type:
        props.resourceKey === 'contact_center.unit_configuration'
          ? 'unit'
          : 'queue',
      resource_id: props.resourceId,
      history: 'true',
      per_page: 1,
    });
    if (current !== generation) return;
    const audit = result.data?.items?.[0];
    if (!matchesAccount(result.data?.account_id) || !audit) {
      throw new Error('No authorized audit');
    }
    const response = await API.configurationReview(props.accountId, audit.id, {
      signal: controller.signal,
    });
    if (current !== generation) return;
    if (!validPreview(response.data, audit)) {
      throw new Error('Local review context mismatch');
    }
    preview.value = response.data.item;
    auditId.value = audit.id;
  } catch (failure) {
    if (current === generation) fail(failure);
  } finally {
    if (current === generation) busy.value = false;
  }
};
const canSave = computed(() =>
  Boolean(
    preview.value &&
      confirmed.value &&
      !busy.value &&
      !ready.value &&
      reason.value.trim().length > 0 &&
      reason.value.trim().length <= 2000
  )
);
const save = async () => {
  if (!canSave.value) return;
  const current = generation;
  const body = {
    expected_context: preview.value.expected_context,
    impact_confirmed: true,
    justification: reason.value.trim(),
  };
  const signature = JSON.stringify(body);
  if (pending?.signature !== signature) {
    pending = {
      signature,
      body: { ...body, request_key: crypto.randomUUID() },
    };
  }
  busy.value = true;
  error.value = '';
  try {
    const response = await API.prepareConfigurationReview(
      props.accountId,
      auditId.value,
      pending.body,
      { signal: controller.signal }
    );
    if (current !== generation) return;
    const item = response.data?.item;
    if (matchesAccount(response.data?.account_id) && item?.current === false) {
      throw Object.assign(new Error('Local review is stale'), {
        code: 'configuration_review_stale',
      });
    }
    if (
      !matchesAccount(response.data?.account_id) ||
      !Number.isSafeInteger(item?.review_audit_id) ||
      item.review_audit_id <= 0 ||
      item.current !== true ||
      item.provider_applied !== false
    ) {
      throw new Error('Unconfirmed local review');
    }
    notify(true, item.review_audit_id);
  } catch (failure) {
    if (current === generation) fail(failure);
  } finally {
    if (current === generation) busy.value = false;
  }
};
const labels = computed(() => ({
  title: t('JRC_APPROVALS.contactCenter.reviewPreparation.title'),
  load: t('JRC_APPROVALS.contactCenter.reviewPreparation.load'),
  help: t('JRC_APPROVALS.contactCenter.reviewPreparation.help'),
  reason: t('JRC_APPROVALS.contactCenter.reviewPreparation.reason'),
  reasonHelp: t('JRC_APPROVALS.contactCenter.reviewPreparation.reasonHelp'),
  confirm: t('JRC_APPROVALS.contactCenter.reviewPreparation.confirm'),
  save: t('JRC_APPROVALS.contactCenter.reviewPreparation.save'),
  ready: t('JRC_APPROVALS.contactCenter.reviewPreparation.ready'),
  error: t('JRC_APPROVALS.contactCenter.reviewPreparation.error'),
  stale: t('JRC_APPROVALS.contactCenter.reviewPreparation.stale'),
  queues: t('JRC_APPROVALS.contactCenter.reviewPreparation.queues'),
  configured_memberships: t(
    'JRC_APPROVALS.contactCenter.reviewPreparation.configured_memberships'
  ),
  team_queue_links: t(
    'JRC_APPROVALS.contactCenter.reviewPreparation.team_queue_links'
  ),
  local_ivrs_in_unit: t(
    'JRC_APPROVALS.contactCenter.reviewPreparation.local_ivrs_in_unit'
  ),
  impactTitle: t('JRC_APPROVALS.contactCenter.reviewPreparation.impactTitle'),
  providerUnknown: t(
    'JRC_APPROVALS.contactCenter.reviewPreparation.providerUnknown'
  ),
}));
const label = key => labels.value[key];
const comparisonLabels = computed(() => ({
  before: t('JRC_APPROVALS.contactCenter.comparison.before'),
  after: t('JRC_APPROVALS.contactCenter.comparison.after'),
}));
const comparisonLabel = key => comparisonLabels.value[key];
const json = value => JSON.stringify(value, null, 2);
const sourceTitle = computed(() =>
  t('JRC_APPROVALS.contactCenter.reviewPreparation.source', {
    unit: preview.value?.unit_name || '',
    source: preview.value?.source_name || '',
  })
);
watch(identity, clear, { flush: 'sync' });
onBeforeUnmount(clear);
</script>

<template>
  <section
    class="min-w-0 space-y-3 rounded-xl border border-n-weak p-3"
    data-configuration-review-preparation
  >
    <h4 class="font-semibold">{{ label('title') }}</h4>
    <p class="text-xs text-n-slate-11">{{ label('help') }}</p>
    <Button
      type="button"
      variant="faded"
      :label="label('load')"
      :disabled="busy || !membership || !resourceId"
      data-configuration-review-load
      @click="load"
    />
    <p
      v-if="error"
      role="alert"
    >
      {{ label(error) }}
    </p>
    <template v-if="preview">
      <p class="break-words text-sm">
        {{ sourceTitle }}
      </p>
      <div class="grid min-w-0 gap-3 sm:grid-cols-2">
        <section
          v-for="(value, index) in preview.comparison"
          :key="index"
          class="min-w-0"
        >
          <h5 class="text-xs font-medium">
            {{ comparisonLabel(index === 0 ? 'before' : 'after') }}
          </h5>
          <div class="max-h-64 min-w-0 overflow-auto break-words text-xs">
            <pre class="whitespace-pre-wrap">{{ json(value) }}</pre>
          </div>
        </section>
      </div>
      <h5 class="text-sm font-medium">{{ label('impactTitle') }}</h5>
      <dl class="grid min-w-0 grid-cols-1 gap-2 text-xs sm:grid-cols-2">
        <div
          v-for="key in [
            'queues',
            'configured_memberships',
            'team_queue_links',
            'local_ivrs_in_unit',
          ]"
          :key="key"
          class="min-w-0"
        >
          <dt class="break-words">{{ label(key) }}</dt>
          <dd>{{ preview.impact[key] }}</dd>
        </div>
      </dl>
      <p class="text-xs text-n-slate-11">{{ label('providerUnknown') }}</p>
      <label class="block text-sm">
        {{ label('reason') }}
        <textarea
          v-model="reason"
          maxlength="2000"
          rows="3"
          :disabled="busy || ready"
          class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 p-2"
          data-configuration-review-reason
        />
      </label>
      <p class="text-xs text-n-slate-11">{{ label('reasonHelp') }}</p>
      <label class="flex min-w-0 gap-2 text-sm">
        <input
          v-model="confirmed"
          type="checkbox"
          :disabled="busy || ready"
          data-configuration-review-confirm
        />
        <span class="break-words">{{ label('confirm') }}</span>
      </label>
      <Button
        type="button"
        :label="label('save')"
        :disabled="!canSave"
        :is-loading="busy"
        data-configuration-review-save
        @click="save"
      />
    </template>
    <p
      v-if="ready"
      role="status"
      data-configuration-review-ready
    >
      {{ label('ready') }}
    </p>
  </section>
</template>
