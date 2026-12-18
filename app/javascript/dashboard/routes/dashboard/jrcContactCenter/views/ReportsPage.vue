<script setup>
import { useI18n } from 'vue-i18n';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import JrcContactCenterAPI from 'dashboard/api/jrcContactCenter';
import { useMapGetter } from 'dashboard/composables/store';
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import VisualShowcasePage from '../components/visual/VisualShowcasePage.vue';
import VisualSectionCard from '../components/visual/VisualSectionCard.vue';
import VisualStatusBadge from '../components/visual/VisualStatusBadge.vue';
import { contactCenterScreen } from '../demo/contactCenterVisualCatalog';

const { t } = useI18n();

const route = useRoute();
const loading = ref(true);
const failed = ref(false);
const metrics = ref(null);
const from = ref('');
const to = ref('');
const accountId = computed(() => route.params.accountId);
const currentUser = useMapGetter('getCurrentUser');
const contextKey = computed(() => {
  const account = currentUser.value?.accounts?.find(
    row => String(row.id) === String(accountId.value)
  );
  return JSON.stringify([
    accountId.value,
    currentUser.value?.id,
    currentUser.value?.type,
    accountMembershipAccess(account),
  ]);
});
const invalidRange = computed(() => {
  if (!from.value && !to.value) return false;
  const start = Date.parse(from.value);
  const end = Date.parse(to.value);
  return (
    !Number.isFinite(start) ||
    !Number.isFinite(end) ||
    end < start ||
    end - start > 366 * 86400000
  );
});
const observedDetail = computed(() =>
  metrics.value
    ? t('JRC_CONTACT_CENTER.REPORTS.OBSERVED_PERIOD', {
        from: metrics.value.from,
        to: metrics.value.to,
      })
    : t('JRC_CONTACT_CENTER.REPORTS.UNOBSERVED')
);
const count = key => metrics.value?.[key] ?? '—';

const reportScreen = computed(() => {
  const source = contactCenterScreen('reports', t);
  const nativeSeconds = metrics.value?.tma_seconds;
  const seconds =
    typeof nativeSeconds === 'number' ||
    (typeof nativeSeconds === 'string' && nativeSeconds.trim() !== '')
      ? Number(nativeSeconds)
      : null;
  const values = [
    count('offered_count'),
    count('abandoned_count'),
    Number.isFinite(seconds) && seconds >= 0
      ? `${Math.floor(seconds / 60)
          .toString()
          .padStart(2, '0')}:${Math.floor(seconds % 60)
          .toString()
          .padStart(2, '0')}`
      : '—',
    '—',
  ];
  const details = [
    observedDetail.value,
    observedDetail.value,
    t('JRC_CONTACT_CENTER.REPORTS.TMA_SOURCE'),
    t('JRC_CONTACT_CENTER.REPORTS.NPS_PENDING'),
  ];
  let status = { label: observedDetail.value, tone: 'blue' };
  if (loading.value) {
    status = { label: t('JRC_CONTACT_CENTER.COMMON.LOADING'), tone: 'blue' };
  } else if (failed.value) {
    status = { label: t('JRC_CONTACT_CENTER.COMMON.ERROR'), tone: 'ruby' };
  }
  return {
    ...source,
    description: t('JRC_CONTACT_CENTER.REPORTS.DESCRIPTION'),
    status,
    primary: null,
    secondary: null,
    actions: [],
    metrics: source.metrics.map((item, index) => ({
      ...item,
      label:
        index === 1 ? t('JRC_CONTACT_CENTER.VISUAL.ABANDONADAS') : item.label,
      value: values[index],
      trend: '',
      detail: details[index],
    })),
  };
});

const operationalRows = computed(() => [
  [t('JRC_CONTACT_CENTER.VISUAL.OFERECIDAS'), count('offered_count'), 'blue'],
  [
    t('JRC_CONTACT_CENTER.VISUAL.ATENDIDAS'),
    count('answered_count'),
    'emerald',
  ],
  [
    t('JRC_CONTACT_CENTER.VISUAL.ABANDONADAS'),
    count('abandoned_count'),
    'ruby',
  ],
  [
    t('JRC_CONTACT_CENTER.VISUAL.TRANSFERIDAS'),
    count('transferred_count'),
    'violet',
  ],
  [
    t('JRC_CONTACT_CENTER.VISUAL.FALLBACK_COE_SAC'),
    count('fallback_count'),
    'amber',
  ],
]);

let generation = 0;
const load = async () => {
  if (invalidRange.value) return;
  generation += 1;
  const version = generation;
  const id = accountId.value;
  loading.value = true;
  failed.value = false;
  metrics.value = null;
  if (!currentUser.value?.id) {
    failed.value = true;
    loading.value = false;
    return;
  }
  try {
    const params = from.value ? { from: from.value, to: to.value } : {};
    const { data } = await JrcContactCenterAPI.reportSummary(id, params);
    if (version !== generation) return;
    if (String(data.account_id) !== String(id) || !data.metrics) {
      throw new Error('Unexpected native report context');
    }
    metrics.value = data.metrics;
  } catch {
    if (version === generation) failed.value = true;
  } finally {
    if (version === generation) loading.value = false;
  }
};
watch(
  contextKey,
  () => {
    from.value = '';
    to.value = '';
    load();
  },
  { immediate: true, flush: 'sync' }
);
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <div data-native-reports>
    <VisualShowcasePage
      :screen="reportScreen"
      :show-demo-badge="false"
      overview-only
    />

    <section class="space-y-5 px-4 pb-6 sm:px-6">
      <div
        v-if="failed"
        role="alert"
        class="rounded-2xl border border-n-amber-6 bg-n-amber-2 p-4 text-sm text-n-amber-11"
      >
        {{ $t('JRC_CONTACT_CENTER.REPORTS.ERROR') }}
      </div>

      <div class="grid gap-5 xl:grid-cols-[minmax(0,1.3fr)_minmax(320px,.7fr)]">
        <VisualSectionCard
          :title="$t('JRC_CONTACT_CENTER.VISUAL.RESUMO_OPERACIONAL_NATIVO')"
          :subtitle="observedDetail"
          icon="i-lucide-chart-column"
          flush
        >
          <div class="divide-y divide-n-weak" :aria-busy="loading">
            <div
              v-for="[label, value, tone] in operationalRows"
              :key="label"
              class="flex items-center justify-between gap-3 px-4 py-4 sm:px-5"
            >
              <span class="text-sm font-medium text-n-slate-11">{{
                label
              }}</span>
              <VisualStatusBadge :label="String(value)" :tone="tone" />
            </div>
          </div>
        </VisualSectionCard>

        <VisualSectionCard
          :title="$t('JRC_CONTACT_CENTER.VISUAL.FILTROS_E_EXPORTACAO')"
          :subtitle="$t('JRC_CONTACT_CENTER.REPORTS.SCOPE')"
          icon="i-lucide-filter"
        >
          <form class="space-y-3" @submit.prevent="load">
            <label class="block">
              <span class="text-xs font-semibold text-n-slate-10">{{
                $t('JRC_CONTACT_CENTER.REPORTS.FROM')
              }}</span>
              <input
                v-model="from"
                data-report-from
                type="date"
                :max="to || undefined"
                class="mt-1.5 w-full min-w-0 rounded-xl border border-n-weak bg-n-solid-1 px-3 py-2.5 text-sm text-n-slate-12"
              />
            </label>
            <label class="block">
              <span class="text-xs font-semibold text-n-slate-10">{{
                $t('JRC_CONTACT_CENTER.REPORTS.TO')
              }}</span>
              <input
                v-model="to"
                data-report-to
                type="date"
                :min="from || undefined"
                class="mt-1.5 w-full min-w-0 rounded-xl border border-n-weak bg-n-solid-1 px-3 py-2.5 text-sm text-n-slate-12"
              />
            </label>
            <p v-if="invalidRange" role="alert" class="text-sm text-n-ruby-11">
              {{ $t('JRC_CONTACT_CENTER.REPORTS.INVALID_RANGE') }}
            </p>
            <div class="grid grid-cols-2 gap-2 pt-1">
              <button
                type="submit"
                :disabled="loading || invalidRange"
                class="rounded-xl bg-n-brand px-3 py-2.5 text-sm font-semibold text-white disabled:opacity-50"
              >
                {{ $t('JRC_CONTACT_CENTER.VISUAL.APLICAR') }}
              </button>
              <button
                type="button"
                disabled
                :title="$t('JRC_CONTACT_CENTER.REPORTS.EXPORT_PENDING')"
                class="rounded-xl border border-n-weak bg-n-solid-1 px-3 py-2.5 text-sm font-semibold text-n-slate-11 opacity-50"
              >
                {{ $t('JRC_CONTACT_CENTER.VISUAL.EXPORTAR') }}
              </button>
            </div>
            <p class="text-xs text-n-slate-11">
              {{ $t('JRC_CONTACT_CENTER.REPORTS.EXPORT_PENDING') }}
            </p>
          </form>
        </VisualSectionCard>
      </div>
    </section>
  </div>
</template>
