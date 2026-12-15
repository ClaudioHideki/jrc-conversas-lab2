<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import API from 'dashboard/api/jrcContactCenter';
import Button from 'dashboard/components-next/button/Button.vue';
import { validConfigurationOrigin } from './configurationOriginPresentation';
import {
  configurationAuditEvidence,
  configurationReviewEvidence,
} from './configurationAuditEvidence';

const props = defineProps({
  request: { type: Object, required: true },
  accountId: { type: [Number, String], default: null },
  memberId: { type: [Number, String], default: null },
});
const { t } = useI18n();
const user = useMapGetter('getCurrentUser');
const membership = computed(() =>
  user.value?.accounts?.find(row => String(row.id) === String(props.accountId))
);
const current = computed(
  () =>
    Boolean(user.value?.id && membership.value && props.memberId) &&
    validConfigurationOrigin(props.request)
);
const authority = computed(() =>
  JSON.stringify([
    props.accountId,
    props.memberId,
    user.value?.id,
    membership.value,
    props.request.id,
    props.request.lock_version,
    props.request.fingerprint,
    props.request.resource_id,
    props.request.resource_type,
    props.request.origin,
  ])
);
const rows = ref(null);
const review = ref(null);
const loading = ref(false);
const error = ref('');
let generation = 0;
let controller = null;
const clear = () => {
  generation += 1;
  controller?.abort();
  controller = null;
  rows.value = null;
  review.value = null;
  loading.value = false;
  error.value = '';
};
const load = async () => {
  clear();
  if (!current.value) return;
  const revision = generation;
  controller = new AbortController();
  loading.value = true;
  try {
    const response = await API.configurationAudit(
      props.accountId,
      props.request.origin.audit_event_id,
      { signal: controller.signal }
    );
    if (revision !== generation) return;
    rows.value = configurationAuditEvidence(
      response.data,
      props.request,
      props.accountId
    );
    review.value = configurationReviewEvidence(response.data.item);
  } catch (failure) {
    if (revision !== generation) return;
    rows.value = null;
    review.value = null;
    error.value = [401, 403, 404].includes(failure?.response?.status)
      ? 'unavailable'
      : 'mismatch';
  } finally {
    if (revision === generation) loading.value = false;
  }
};
const fieldLabels = computed(() => ({
  code: t('JRC_APPROVALS.contactCenter.comparison.fields.code'),
  name: t('JRC_APPROVALS.contactCenter.comparison.fields.name'),
  kind: t('JRC_APPROVALS.contactCenter.comparison.fields.kind'),
  status: t('JRC_APPROVALS.contactCenter.comparison.fields.status'),
  timezone: t('JRC_APPROVALS.contactCenter.comparison.fields.timezone'),
  parent_unit_id: t(
    'JRC_APPROVALS.contactCenter.comparison.fields.parent_unit_id'
  ),
  settings: t('JRC_APPROVALS.contactCenter.comparison.fields.settings'),
  unit_id: t('JRC_APPROVALS.contactCenter.comparison.fields.unit_id'),
  service_kind: t('JRC_APPROVALS.contactCenter.comparison.fields.service_kind'),
  strategy: t('JRC_APPROVALS.contactCenter.comparison.fields.strategy'),
  max_wait_seconds: t(
    'JRC_APPROVALS.contactCenter.comparison.fields.max_wait_seconds'
  ),
  active_from: t('JRC_APPROVALS.contactCenter.comparison.fields.active_from'),
  active_until: t('JRC_APPROVALS.contactCenter.comparison.fields.active_until'),
}));
const fieldName = key =>
  Object.hasOwn(fieldLabels.value, key) ? fieldLabels.value[key] : key;
const referenceLabels = computed(() => ({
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
}));
const errorMessage = computed(() =>
  error.value === 'unavailable'
    ? t('JRC_APPROVALS.contactCenter.comparison.unavailable')
    : t('JRC_APPROVALS.contactCenter.comparison.mismatch')
);
const display = value =>
  value === undefined ? '—' : JSON.stringify(value, null, 2);
watch(authority, load, { flush: 'sync', immediate: true });
onBeforeUnmount(clear);
</script>

<template>
  <section
    class="min-w-0 space-y-3 rounded-xl border border-n-weak p-3 text-sm"
    data-configuration-approval-comparison
  >
    <h3 class="font-semibold">
      {{ t('JRC_APPROVALS.contactCenter.comparison.title') }}
    </h3>
    <p class="break-words text-xs text-n-slate-11">
      {{ t('JRC_APPROVALS.contactCenter.comparison.help') }}
    </p>
    <Button
      type="button"
      variant="faded"
      :label="t('JRC_APPROVALS.contactCenter.comparison.load')"
      :disabled="!current || loading"
      :is-loading="loading"
      data-configuration-comparison-load
      @click="load"
    />
    <p
      v-if="error"
      role="alert"
      class="break-words text-n-ruby-11"
    >
      {{ errorMessage }}
    </p>
    <section
      v-if="review"
      class="min-w-0 space-y-2"
      data-configuration-review-summary
    >
      <h4 class="font-medium">
        {{ t('JRC_APPROVALS.contactCenter.reviewPreparation.reason') }}
      </h4>
      <p class="whitespace-pre-wrap break-words text-sm">
        {{ review.justification }}
      </p>
      <h4 class="font-medium">
        {{ t('JRC_APPROVALS.contactCenter.reviewPreparation.impactTitle') }}
      </h4>
      <dl class="grid min-w-0 gap-2 text-xs sm:grid-cols-2">
        <div
          v-for="reference in review.configuredReferences"
          :key="reference.key"
          class="min-w-0"
        >
          <dt class="break-words">
            {{ referenceLabels[reference.key] }}
          </dt>
          <dd>{{ reference.count }}</dd>
        </div>
      </dl>
      <p class="break-words text-xs text-n-slate-11">
        {{ t('JRC_APPROVALS.contactCenter.reviewPreparation.providerUnknown') }}
      </p>
    </section>
    <p
      v-if="rows && !rows.length"
      role="status"
    >
      {{ t('JRC_APPROVALS.contactCenter.comparison.unchanged') }}
    </p>
    <div
      v-if="rows"
      class="min-w-0 space-y-3"
      data-configuration-comparison-values
    >
      <article
        v-for="row in rows"
        :key="row.key"
        class="min-w-0 rounded-lg bg-n-alpha-2 p-3"
      >
        <h4 class="break-words font-medium">{{ fieldName(row.key) }}</h4>
        <div class="mt-2 grid min-w-0 gap-3 sm:grid-cols-2">
          <section class="min-w-0">
            <h5 class="text-xs font-medium text-n-slate-11">
              {{ t('JRC_APPROVALS.contactCenter.comparison.before') }}
            </h5>
            <div
              class="mt-1 max-h-64 min-w-0 overflow-auto break-words text-xs"
            >
              <pre class="whitespace-pre-wrap">{{ display(row.before) }}</pre>
            </div>
          </section>
          <section class="min-w-0">
            <h5 class="text-xs font-medium text-n-slate-11">
              {{ t('JRC_APPROVALS.contactCenter.comparison.after') }}
            </h5>
            <div
              class="mt-1 max-h-64 min-w-0 overflow-auto break-words text-xs"
            >
              <pre class="whitespace-pre-wrap">{{ display(row.after) }}</pre>
            </div>
          </section>
        </div>
      </article>
    </div>
  </section>
</template>
