<script setup>
import { computed, getCurrentInstance, onBeforeUnmount, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useServiceDesk } from '../composables/useServiceDesk';
import KpiCard from './KpiCard.vue';
import { metricTones, metricIcons } from '../helpers/visualTheme';
import State from './ServiceDeskState.vue';
import Button from 'dashboard/components-next/button/Button.vue';
const props = defineProps({
  query: { type: Object, default: () => ({}) },
  referenceLayout: Boolean,
  compactCards: Boolean,
  supervision: { type: Object, default: null },
  breakdown: { type: Boolean, default: false },
  compact: { type: Boolean, default: false },
  dashboardSource: { type: Object, default: null },
});
const emit = defineEmits(['status-filter', 'metric-filter', 'retry']);
const { t, locale } = useI18n();
const label = key => t(`JRC_SERVICE_DESK.MANAGEMENT_OVERVIEW.${key}`);
const session = useServiceDesk();
const key = `kpis:${getCurrentInstance().uid}`;
const result = computed(
  () =>
    props.dashboardSource ||
    session.operations?.resource(key) || { status: 'idle', data: null }
);
const metrics = computed(() => {
  let names = ['total', 'active', 'open', 'waiting', 'resolved'];
  if (props.referenceLayout) names = ['active', 'open', 'resolved'];
  if (props.compact) names = ['total', 'active', 'waiting', 'resolved'];
  return names.map(name => {
    let value = null;
    if (result.value.status === 'ready') {
      if (name === 'resolved') {
        value =
          result.value.data.phases.resolved + result.value.data.phases.closed;
      } else {
        value = Object.hasOwn(result.value.data.phases, name)
          ? result.value.data.phases[name]
          : result.value.data[name];
      }
    }
    return { name, value };
  });
});
const slaCompliance = computed(() => {
  const sla = props.supervision?.sla;
  const total = (sla?.completed_met ?? 0) + (sla?.completed_breached ?? 0);
  if (!total) return null;
  return Math.round((100 * sla.completed_met) / total);
});
const slaComplianceLabel = computed(() =>
  slaCompliance.value === null
    ? ''
    : new Intl.NumberFormat(locale.value.replace('_', '-'), {
        style: 'percent',
      }).format(slaCompliance.value / 100)
);
const load = ({ background = false } = {}) => {
  if (props.dashboardSource !== null) return undefined;
  if (
    session.state.status === 'ready' &&
    session.state.context?.capabilities?.dashboard?.index === true
  )
    return session.operations?.read(key, 'dashboard', {
      query: props.query,
      background,
    });
  return undefined;
};
watch(
  [() => props.query, () => session.state.status, () => props.dashboardSource],
  () => load(),
  { immediate: true, deep: true }
);
watch(
  () => session.operations?.state.revision,
  () => load({ background: true })
);
onBeforeUnmount(() => session.operations?.cancel(key));
</script>

<template>
  <div
    v-if="session.state.context?.capabilities?.dashboard?.index === true"
    class="mb-4"
  >
    <div
      class="mb-3 grid grid-cols-2 gap-3"
      :class="
        compact
          ? 'lg:grid-cols-4'
          : referenceLayout
            ? 'lg:grid-cols-3 xl:grid-cols-6'
            : 'xl:grid-cols-5'
      "
    >
      <KpiCard
        v-for="metric in metrics"
        :key="metric.name"
        :compact="compactCards || compact || referenceLayout"
        :label="t(`JRC_SERVICE_DESK.OPS.KPI.${metric.name}`)"
        :value="metric.value"
        :tone="
          referenceLayout
            ? { active: 'blue', open: 'cyan', resolved: 'teal' }[metric.name]
            : metricTones[metric.name]
        "
        :icon="metricIcons[metric.name]"
        :interactive="result.status === 'ready'"
        @activate="emit('metric-filter', metric.name)"
      />
      <KpiCard
        v-if="referenceLayout"
        compact
        :label="label('breached_deadlines')"
        :value="supervision?.sla?.running_breached ?? null"
        tone="ruby"
        icon="i-lucide-triangle-alert"
      />
      <KpiCard
        v-if="referenceLayout"
        compact
        :label="label('sla_compliance')"
        :value="slaCompliance"
        :display-value="slaComplianceLabel"
        tone="amber"
        icon="i-lucide-target"
        :hint="label('sla_compliance_hint')"
      />
      <KpiCard
        v-if="referenceLayout"
        :label="t('JRC_SERVICE_DESK.REFINEMENT.overview.csat')"
        compact
        :value="null"
        tone="iris"
        icon="i-lucide-smile"
        :hint="t('JRC_SERVICE_DESK.REFINEMENT.overview.csat_unavailable')"
      />
    </div>
    <State
      v-if="!['ready', 'idle'].includes(result.status)"
      :status="result.status"
      compact
      retry
      @retry="dashboardSource !== null ? emit('retry') : load()"
    />
    <p
      v-if="result.status === 'ready' && !compact && !referenceLayout"
      class="text-xs text-n-slate-11"
    >
      {{ t('JRC_SERVICE_DESK.OPS.kpi_rule') }}
    </p>
    <div
      v-if="breakdown && result.status === 'ready'"
      class="mb-4 grid gap-2 rounded-xl border border-n-weak bg-n-solid-1 p-3"
    >
      <h3 class="text-sm font-semibold">
        {{ t('JRC_SERVICE_DESK.OVERVIEW.distribution') }}
      </h3>
      <p v-if="result.data.by_status.length === 0" class="text-sm">
        {{ t('JRC_SERVICE_DESK.COMMON.no_records') }}
      </p>
      <div
        v-for="row in result.data.by_status"
        :key="row.id"
        class="flex gap-3 items-center"
      >
        <Button
          size="xs"
          variant="ghost"
          color="slate"
          :label="row.name"
          @click="emit('status-filter', row.id)"
        />
        <progress
          class="flex-1 accent-blue-700"
          :value="row.count"
          :max="Math.max(result.data.total, 1)"
          :aria-label="row.name"
        />
        <span class="text-sm tabular-nums">{{ row.count }}</span>
      </div>
    </div>
  </div>
</template>
