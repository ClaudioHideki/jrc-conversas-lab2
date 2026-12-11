<script setup>
import { computed } from 'vue';
import { RouterView, useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import ModuleTabs from 'dashboard/components-next/navigation/ModuleTabs.vue';
import { moduleTabClasses } from 'dashboard/components-next/navigation/moduleTabClasses';
import Button from 'dashboard/components-next/button/Button.vue';
import { provideServiceDesk } from './composables/useServiceDesk';
import { SERVICE_DESK_ROUTES, serviceDeskRouteName } from './routeDefinitions';
import { screenAccessible, landingScreen } from './helpers/nativeIntegration';
import Breadcrumb from 'dashboard/components-next/breadcrumb/Breadcrumb.vue';
import ServiceDeskState from './components/ServiceDeskState.vue';
import ScreenGuidance from './components/ScreenGuidance.vue';
import WriteFeedback from './components/WriteFeedback.vue';
import './serviceDesk.css';
import { crmControlClasses } from '../crm/crmControlClasses';
const { t, tm } = useI18n();
const route = useRoute();
const router = useRouter();
const session = provideServiceDesk();
const { state, enabled, accountId, userId } = session;
const groups = ['operation', 'governance', 'management'];
const screenLabels = computed(() => ({
  ...tm('JRC_SERVICE_DESK.SCREENS'),
  policies: t('JRC_SERVICE_DESK.EXPERIENCE.manage_policies'),
}));
const primaryKeys = [
  'overview',
  'tickets',
  'mine',
  'sla',
  'assignees',
  'reports',
];
const showOverview = computed(() =>
  screenAccessible(
    state.context,
    SERVICE_DESK_ROUTES.find(item => item.key === 'overview')
  )
);
const primaryEntries = computed(() =>
  primaryKeys
    .map(key => SERVICE_DESK_ROUTES.find(item => item.key === key))
    .filter(item => screenAccessible(state.context, item))
    .filter(item => item.key !== 'tickets' || !showOverview.value)
    .map(item => ({
      ...item,
      label: screenLabels.value[item.key],
    }))
);
const groupLabels = computed(() => ({
  operation: t('JRC_SERVICE_DESK.GROUPS.operation'),
  governance: t('JRC_SERVICE_DESK.GROUPS.governance'),
  management: t('JRC_SERVICE_DESK.GROUPS.management'),
}));
const activeScreen = computed(() => route.meta.serviceDeskScreen || 'overview');
const managementOverview = computed(
  () => activeScreen.value === 'overview' && state.status === 'ready'
);
const overviewTabClasses = (_tone, active) =>
  active
    ? '!rounded-none !border-x-0 !border-t-0 !border-b-2 !border-n-blue-9 !text-n-blue-11'
    : '!border-transparent !font-medium !text-n-slate-11 hover:!bg-n-blue-2';
const activeNavigationKey = computed(() =>
  activeScreen.value === 'tickets' && showOverview.value
    ? 'overview'
    : activeScreen.value
);
const entries = group =>
  SERVICE_DESK_ROUTES.filter(
    item =>
      item.group === group &&
      !primaryKeys.includes(item.key) &&
      screenAccessible(state.context, item)
  );
const to = key => ({
  name: serviceDeskRouteName(key),
  params: { accountId: accountId.value },
  query: ['overview', 'tickets', 'mine', 'sla', 'reports'].includes(key)
    ? { customer_segment_id: route.query.customer_segment_id }
    : {},
});
const clearCustomerSegment = async () => {
  const query = { ...route.query };
  delete query.customer_segment_id;
  delete query.page;
  await router.replace({ query });
  await session.retry();
};
const tabTones = {
  overview: 'blue',
  tickets: 'teal',
  mine: 'violet',
  sla: 'amber',
  assignees: 'cyan',
  reports: 'rose',
};
const navigationItems = computed(() =>
  primaryEntries.value.map(item => ({
    ...item,
    tone: tabTones[item.key],
    to: to(item.key),
  }))
);
const navigationGroups = computed(() =>
  groups.map(group => ({
    key: group,
    label: groupLabels.value[group],
    icon: {
      operation: 'i-lucide-workflow',
      governance: 'i-lucide-shield-check',
      management: 'i-lucide-settings',
    }[group],
    tone: { operation: 'cyan', governance: 'violet', management: 'rose' }[
      group
    ],
    entries: entries(group).map(item => ({
      ...item,
      label: screenLabels.value[item.key],
      to: to(item.key),
    })),
  }))
);
const screenAllowed = computed(() =>
  screenAccessible(
    state.context,
    SERVICE_DESK_ROUTES.find(item => item.key === activeScreen.value)
  )
);
const breadcrumbs = computed(() => {
  const landing = landingScreen(state.context);
  const items = [
    { label: t('JRC_SERVICE_DESK.MODULE'), route: landing && to(landing) },
  ];
  if (['detail', 'edit'].includes(activeScreen.value))
    items.push({
      label: t('JRC_SERVICE_DESK.SCREENS.tickets'),
      route: to('tickets'),
    });
  items.push({ label: screenLabels.value[activeScreen.value] });
  return items;
});
const blocked = computed(() =>
  ['denied', 'unauthenticated', 'invalid_contract', 'disabled'].includes(
    state.status
  )
);
</script>

<template>
  <div
    class="jrc-service-desk-root flex flex-1 min-w-0 min-h-0 !flex-col"
    :class="[crmControlClasses, activeScreen === 'assets' && 'h-full']"
    data-testid="jrc-service-desk"
  >
    <template v-if="enabled">
      <main
        :key="`${accountId}:${userId}`"
        class="min-h-0 min-w-0 flex-1 overflow-auto p-4 xl:p-5"
        :class="
          managementOverview
            ? 'bg-n-solid-1'
            : 'bg-gradient-to-br from-blue-100/80 via-sky-50/70 to-indigo-100/70 dark:from-n-solid-1 dark:via-n-solid-2 dark:to-n-solid-1'
        "
      >
        <Button
          v-if="blocked && route.query.customer_segment_id"
          class="mb-4"
          :label="t('CRM.CORPORATE_SEGMENTS.CLEAR_FILTER')"
          variant="outline"
          color="slate"
          @click="clearCustomerSegment"
        />
        <Breadcrumb
          v-if="state.status === 'ready' && !managementOverview"
          :items="breadcrumbs"
          @click="item => item.route && router.push(item.route)"
        />
        <header
          v-if="managementOverview"
          class="mb-3 flex flex-wrap items-center justify-between gap-3"
        >
          <div>
            <h2 class="m-0 text-xl font-bold text-n-slate-12">
              {{ t('JRC_SERVICE_DESK.MODULE') }}
            </h2>
            <p class="m-0 text-sm text-n-slate-11">
              {{ t('JRC_SERVICE_DESK.MANAGEMENT_OVERVIEW.subtitle') }}
            </p>
          </div>
          <Button
            v-if="
              state.context?.units.some(
                unit => unit.permissions.create_ticket === true
              )
            "
            :label="t('JRC_SERVICE_DESK.COMMON.open_structure')"
            icon="i-lucide-plus"
            size="sm"
            @click="router.push(to('new'))"
          />
        </header>
        <ModuleTabs
          v-if="
            state.status === 'ready' &&
            !['detail', 'edit', 'new'].includes(activeScreen)
          "
          class="mb-4"
          :compact="managementOverview"
          :tab-classes="
            managementOverview ? overviewTabClasses : moduleTabClasses
          "
          :label="t('JRC_SERVICE_DESK.REDESIGN_LIST.navigation')"
          :items="navigationItems"
          :groups="navigationGroups"
          :active-key="activeNavigationKey"
        />
        <div
          v-if="state.status !== 'ready' && !blocked"
          class="sd-context-notice"
        >
          <span>
            {{ t('JRC_SERVICE_DESK.SCOPE.contract_pending') }}
          </span>
          <Button
            :label="t('JRC_SERVICE_DESK.COMMON.retry')"
            size="xs"
            variant="ghost"
            :disabled="state.status === 'loading'"
            @click="session.retry()"
          />
        </div>
        <WriteFeedback
          v-if="session.operations.state.notice"
          :status="session.operations.state.notice"
        />
        <template v-if="blocked">
          <ServiceDeskState
            :status="state.status"
            retry
            @retry="session.retry()"
          />
          <Button
            v-if="activeScreen !== 'new'"
            class="mx-auto mt-4"
            :label="t('JRC_SERVICE_DESK.SCREENS.new')"
            icon="i-lucide-plus"
            @click="router.push(to('new'))"
          />
        </template>
        <ServiceDeskState
          v-else-if="state.status !== 'ready'"
          :status="state.status"
          retry
          @retry="session.retry()"
        />
        <ServiceDeskState v-else-if="!screenAllowed" status="denied" />
        <template v-else>
          <RouterView :key="`${accountId}:${userId}:${activeScreen}`" />
          <ScreenGuidance
            v-if="!['detail', 'edit', 'new'].includes(activeScreen)"
            :screen="activeScreen"
            class="mt-4"
          />
        </template>
      </main>
    </template>
    <ServiceDeskState v-else status="disabled" />
  </div>
</template>
