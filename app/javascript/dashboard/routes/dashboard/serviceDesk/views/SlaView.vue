<script setup>
import { computed } from 'vue';
import { downloadCsv, metricRows } from '../helpers/csvExport';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import SupervisorPanel from '../components/SupervisorPanel.vue';
import LiveKpis from '../components/LiveKpis.vue';
import TicketFilters from '../components/TicketFilters.vue';
import State from '../components/ServiceDeskState.vue';
import { useServiceDesk } from '../composables/useServiceDesk';
import { metricQuery } from '../helpers/screenExperience';
import { serviceDeskRouteName } from '../routeDefinitions';
import { useSupervisionReport } from '../composables/useSupervisionReport.js';
import { routeQuery } from '../helpers/query';
import { observedSlaAverages, secondsToMinutes } from '../helpers/observedSla';
const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const session = useServiceDesk();
const filters = computed(() => route.query);
const apply = query => router.replace({ query: routeQuery(query) });
const { result, status, load } = useSupervisionReport(
  session,
  () => filters.value
);
const slaData = computed(() => result.value?.supervision || null);
const canExport = computed(() => status.value === 'ready');
const exportCsv = () => {
  if (!canExport.value) return;

  const rows = metricRows(slaData.value).map(([key, value]) =>
    observedSlaAverages.some(field => key === `sla.${field}`)
      ? [key.replace(/_seconds$/, '_minutes'), secondsToMinutes(value)]
      : [key, value]
  );
  downloadCsv(
    [
      [
        t('JRC_SERVICE_DESK.REPORT_EXPERIENCE.field'),
        t('JRC_SERVICE_DESK.REPORT_EXPERIENCE.value'),
      ],
      ...rows,
    ],
    'sla-indicadores.csv'
  );
};
defineExpose({ canExport, exportCsv });
</script>

<template>
  <section class="grid gap-4">
    <header class="sd-page-heading">
      <div>
        <h2 class="sd-page-title">{{ t('JRC_SERVICE_DESK.SCREENS.sla') }}</h2>
        <p class="sd-page-subtitle">
          {{ t('JRC_SERVICE_DESK.EXPERIENCE.help.sla') }}
        </p>
      </div>
    </header>
    <TicketFilters :query="filters" @apply="apply" />
    <LiveKpis
      compact-cards
      :query="filters"
      @metric-filter="
        router.push({
          name: serviceDeskRouteName('tickets'),
          params: { accountId: session.accountId.value },
          query: metricQuery(filters, $event),
        })
      "
    />
    <SupervisorPanel v-if="status === 'ready'" :data="slaData" />
    <State v-else :status="status" retry @retry="load" />
  </section>
</template>
