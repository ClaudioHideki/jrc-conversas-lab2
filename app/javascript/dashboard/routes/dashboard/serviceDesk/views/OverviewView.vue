<script setup>
import { downloadCsv, metricRows } from '../helpers/csvExport';
import { computed, nextTick, onBeforeUnmount, ref, watch } from 'vue';
import { useRouter, useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import LiveKpis from '../components/LiveKpis.vue';
import OverviewSignals from '../components/OverviewSignals.vue';
import TicketFilters from '../components/TicketFilters.vue';
import Panel from '../components/ServiceDeskPanel.vue';
import State from '../components/ServiceDeskState.vue';
import TicketTable from '../components/TicketTable.vue';
import PaginationFooter from 'dashboard/components-next/pagination/PaginationFooter.vue';
import OverviewOperations from '../components/OverviewOperations.vue';
import { ticketListContext } from '../helpers/ticketNavigation';
import { metricQuery } from '../helpers/screenExperience.js';
import { useServiceDesk } from '../composables/useServiceDesk';
import { serviceDeskRouteName } from '../routeDefinitions';
import { canRead } from '../helpers/access';
const { t } = useI18n();
const router = useRouter();
const route = useRoute();
const session = useServiceDesk();
const key = 'overview:recent';
const recent = computed(() => session.resource(key));
const attentionKey = 'overview:attention';
const attention = ref(null);
const attentionPanel = ref(null);
const attentionResult = computed(() => session.resource(attentionKey));
const loadAttention = (kind, page = 1) => {
  const opening = attention.value !== kind;
  attention.value = kind;
  if (opening)
    nextTick(() =>
      attentionPanel.value?.$el?.scrollIntoView?.({ block: 'nearest' })
    );
  const query = { ...route.query, attention: kind, page, per_page: 10 };
  return session.load(attentionKey, 'tickets', query);
};
const closeAttention = () => {
  attention.value = null;
  session.resetResource(attentionKey);
};
const dashboardKey = 'overview:dashboard';
const dashboard = computed(
  () =>
    session.operations?.resource(dashboardKey) || { status: 'idle', data: null }
);
const context = computed(() => session.state.context);
const supervision = computed(() => dashboard.value.data?.supervision?.data);
const reportStatus = computed(() =>
  dashboard.value.status === 'ready'
    ? dashboard.value.data.supervision.status
    : dashboard.value.status
);
const reloadDashboard = ({ background = false } = {}) => {
  if (
    session.state.status === 'ready' &&
    session.state.context?.capabilities?.dashboard?.index === true
  )
    return session.operations?.read(dashboardKey, 'dashboard', {
      query: route.query,
      includeSupervision: true,
      background,
    });
  return undefined;
};
const load = ({ background = false } = {}) =>
  session.load(
    key,
    'tickets',
    {
      ...route.query,
      page: 1,
      per_page: 5,
      sort: 'updated_at_desc',
    },
    null,
    { background }
  );
watch(
  [() => session.state.status, () => route.query],
  () => {
    load();
    reloadDashboard();
    closeAttention();
  },
  { immediate: true }
);
watch(
  () => session.operations?.state.revision,
  () => {
    if (session.state.status !== 'ready') return;
    load({ background: true });
    reloadDashboard({ background: true });
  }
);
onBeforeUnmount(() => {
  session.resetResource(key);
  closeAttention();
  session.operations?.cancel(dashboardKey);
});
const go = (name, ticketId, filters = {}) => {
  let query;
  if (['tickets', 'mine', 'sla'].includes(name)) {
    query = {
      ...route.query,
      ...filters,
      ...(name === 'mine' ? { mine: 'true', assignment: undefined } : {}),
    };
  } else if (['queues', 'tasks', 'approvals'].includes(name)) {
    query = {
      unit_id: route.query.unit_id,
      operator_company_id: route.query.operator_company_id,
      ...(filters.status ? { status: filters.status } : {}),
    };
  } else if (name === 'detail') {
    query = ticketListContext('tickets', route.query);
  }
  return router.push({
    name: serviceDeskRouteName(name),
    params: {
      accountId: session.accountId.value,
      ...(ticketId ? { ticketId } : {}),
    },
    ...(query ? { query } : {}),
  });
};
const filterStatus = statusId =>
  router.push({
    name: serviceDeskRouteName('tickets'),
    params: { accountId: session.accountId.value },
    query: { ...route.query, phase: undefined, status_id: statusId, page: '1' },
  });
const canExport = computed(() => dashboard.value.status === 'ready');
const exportCsv = () => {
  if (canExport.value)
    downloadCsv(
      [
        [
          t('JRC_SERVICE_DESK.REPORT_EXPERIENCE.field'),
          t('JRC_SERVICE_DESK.REPORT_EXPERIENCE.value'),
        ],
        ...metricRows(dashboard.value.data),
      ],
      'dashboard-indicadores.csv'
    );
};
defineExpose({ canExport, exportCsv });
</script>

<template>
  <section>
    <TicketFilters
      compact
      overview
      :query="route.query"
      @apply="router.push({ query: $event })"
    />
    <LiveKpis
      reference-layout
      :dashboard-source="dashboard"
      :supervision="reportStatus === 'ready' ? supervision : null"
      :query="route.query"
      @retry="reloadDashboard"
      @status-filter="filterStatus"
      @metric-filter="
        router.push({
          name: serviceDeskRouteName('tickets'),
          params: { accountId: session.accountId.value },
          query: metricQuery(route.query, $event),
        })
      "
    />
    <OverviewOperations
      v-if="reportStatus === 'ready' && supervision"
      :data="supervision"
      :can-view-tickets="canRead(context, 'tickets')"
      :can-view-sla="canRead(context, 'sla')"
      @navigate="go($event.name, null, $event.query || {})"
      @attention="loadAttention($event)"
    />
    <State
      v-else-if="
        canRead(context, 'reports') &&
        !['idle', 'ready', 'unavailable'].includes(reportStatus)
      "
      :status="reportStatus"
      compact
      retry
      @retry="reloadDashboard"
    />
    <Panel
      v-if="attention"
      ref="attentionPanel"
      class="mt-3"
      :title="
        t(
          `JRC_SERVICE_DESK.MANAGEMENT_OVERVIEW.${attention === 'breached' ? 'breached_deadlines' : 'unassigned_active'}`
        )
      "
      compact
    >
      <template #actions>
        <Button
          size="xs"
          variant="ghost"
          icon="i-lucide-x"
          :label="t('JRC_SERVICE_DESK.COMMON.close')"
          @click="closeAttention"
        />
      </template>
      <template v-if="attentionResult.status === 'ready'">
        <TicketTable
          compact
          :items="attentionResult.items"
          @open="go('detail', $event)"
          @preview="go('detail', $event)"
        />
        <PaginationFooter
          v-if="attentionResult.meta?.total > 10"
          :current-page="attentionResult.meta.page"
          :total-items="attentionResult.meta.total"
          :items-per-page="attentionResult.meta.per_page"
          @update:current-page="loadAttention(attention, $event)"
        />
      </template>
      <State
        v-else
        :status="attentionResult.status"
        compact
        retry
        @retry="loadAttention(attention)"
      />
    </Panel>
    <div
      class="mt-3 grid items-start gap-3 xl:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]"
    >
      <Panel
        :title="t('JRC_SERVICE_DESK.OVERVIEW.recent')"
        icon="i-lucide-ticket"
        compact
      >
        <template #actions>
          <Button
            v-if="canRead(context, 'tickets')"
            size="xs"
            variant="ghost"
            :label="t('JRC_SERVICE_DESK.OVERVIEW.recent_link')"
            @click="go('tickets')"
          />
        </template>
        <TicketTable
          v-if="recent.status === 'ready'"
          compact
          :items="recent.items"
          @open="go('detail', $event)"
          @preview="go('detail', $event)"
        />
        <State
          v-else
          :status="recent.status"
          retry
          @retry="session.state.status === 'ready' ? load() : session.retry()"
        />
      </Panel>
      <div class="grid gap-3">
        <OverviewSignals
          kind="team"
          :data="reportStatus === 'ready' ? supervision : null"
        />
        <OverviewSignals
          kind="activity"
          :tickets="recent.status === 'ready' ? recent.items : []"
          :loading="recent.status === 'loading'"
          @open="go('detail', $event)"
        />
        <div class="flex flex-wrap gap-2">
          <Button
            v-for="screen in [
              'mine',
              'queues',
              'tasks',
              'approvals',
              'surveys',
            ].filter(key => canRead(context, key === 'mine' ? 'tickets' : key))"
            :key="screen"
            variant="outline"
            color="slate"
            size="xs"
            :label="t(`JRC_SERVICE_DESK.SCREENS.${screen}`)"
            @click="go(screen)"
          />
        </div>
      </div>
    </div>
  </section>
</template>
