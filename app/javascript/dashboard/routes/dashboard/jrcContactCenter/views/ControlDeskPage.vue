<script setup>
import ControlDeskSummary from '../components/ControlDeskSummary.vue';
import { deskQuery, showCatalogSync } from '../controlDeskView';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import API from 'dashboard/api/jrcContactCenter';
import { useMapGetter } from 'dashboard/composables/store';
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import OperatorDesk from '../components/OperatorDesk.vue';
import AgentDesk from '../components/AgentDesk.vue';
import AdministrationSection from '../components/AdministrationSection.vue';
import ConfigurationAuditPage from '../components/ConfigurationAuditPage.vue';
import RecentConfigurationActivity from '../components/RecentConfigurationActivity.vue';
import AdministrationPendingAlerts from '../components/AdministrationPendingAlerts.vue';
import RoutingDraftWorkspace from '../components/RoutingDraftWorkspace.vue';

const route = useRoute();
const { t } = useI18n();
const data = ref(null);
const loading = ref(false);
const failed = ref(false);
let generation = 0;
const accountId = computed(() => route.params.accountId);
const currentUser = useMapGetter('getCurrentUser');
const membership = computed(() =>
  currentUser.value?.accounts?.find(
    row => String(row.id) === String(accountId.value)
  )
);
const contextKey = computed(() =>
  JSON.stringify([
    accountId.value,
    currentUser.value?.id,
    currentUser.value?.type,
    accountMembershipAccess(membership.value),
  ])
);
const section = computed(() => route.params.section || '');
const icons = {
  numbers: 'i-lucide-phone',
  extensions: 'i-lucide-grip',
  queues: 'i-lucide-users',
  ivr: 'i-lucide-network',
  hours: 'i-lucide-calendar',
  audio: 'i-lucide-volume-2',
  agents: 'i-lucide-user-round',
  pauses: 'i-lucide-circle-pause',
  closures: 'i-lucide-flag',
  distribution: 'i-lucide-shuffle',
  permissions: 'i-lucide-users',
  recordings: 'i-lucide-mic',
  pabx: 'i-lucide-server',
  operator: 'i-lucide-building-2',
  approvals: 'i-lucide-shield-check',
  general: 'i-lucide-settings',
  integrations: 'i-lucide-plug',
};
// Keep the catalog separate from data.cards, the server-authorized sections.
const catalogAccountId = '1';
const overviewCards = computed(() => {
  const cards = data.value?.cards ?? [];
  if (
    String(accountId.value) !== catalogAccountId ||
    String(data.value?.account_id) !== catalogAccountId ||
    membership.value?.role !== 'administrator'
  ) {
    return cards.map(card => ({ key: card.key, card }));
  }

  const authorized = new Map(cards.map(card => [card.key, card]));
  const keys = new Set([...Object.keys(icons), ...authorized.keys()]);
  if (!authorized.has('agents')) keys.delete('agents');
  if (!authorized.has('operator')) keys.delete('operator');
  const sections = new Set(data.value.desk_sections ?? []);
  return Array.from(keys, key => ({
    key,
    card: authorized.get(key),
    navigable: Object.hasOwn(icons, key) && sections.has(key),
  }));
});
const countLabels = computed(() => ({
  queues: t('JRC_CONTACT_CENTER.ADMIN.QUEUE_COUNT'),
  closures: t('JRC_CONTACT_CENTER.ADMIN.PENDING_ACW_COUNT'),
  general: t('JRC_CONTACT_CENTER.ADMIN.UNIT_COUNT'),
}));
const stateLabels = computed(() => ({
  available: t('JRC_CONTACT_CENTER.ADMIN.STATES.available'),
  read_only: t('JRC_CONTACT_CENTER.ADMIN.STATES.read_only'),
  native_module: t('JRC_CONTACT_CENTER.ADMIN.STATES.native_module'),
  operator_setup: t('JRC_CONTACT_CENTER.OPERATOR_DESK.SETUP'),
  pending_contract: t('JRC_CONTACT_CENTER.ADMIN.STATES.pending_contract'),
}));
const destination = key => ({
  name: 'jrc_contact_center_admin_section',
  params: { accountId: accountId.value, section: key },
  query: route.query,
});
const selected = computed(() =>
  data.value?.cards.find(card => card.key === section.value)
);
const sectionOverview = computed(() =>
  overviewCards.value.find(
    item => item.key === section.value && item.navigable && !item.card
  )
);
const observedAt = computed(() => {
  const value = data.value?.observed_at;
  return typeof value === 'string' && Number.isFinite(Date.parse(value))
    ? new Date(value).toISOString()
    : null;
});
const desk = key => t(`JRC_CONTACT_CENTER.DESK_HOME.${key}`);
const showDetails = ref(false);
watch([contextKey, section], () => {
  showDetails.value = false;
});
const localTime = computed(
  () =>
    observedAt.value && new Date(observedAt.value).toLocaleTimeString('pt-BR')
);
const sectionTitle = computed(() => {
  const key = section.value;
  if (
    !key ||
    !(
      selected.value ||
      sectionOverview.value ||
      (key === 'audit' && data.value?.capabilities.audit) ||
      (key === 'events' && data.value?.capabilities.control)
    )
  )
    return t('JRC_CONTACT_CENTER.ADMIN.TITLE');
  return [
    'permissions',
    'queues',
    'audio',
    'pauses',
    'closures',
    'pabx',
    'recordings',
    'audit',
    'events',
  ].includes(key)
    ? desk('SECTIONS.' + key)
    : t(`JRC_CONTACT_CENTER.ADMIN.CARDS.${key}.NAME`);
});
const load = async (change = null) => {
  generation += 1;
  const version = generation;
  // Keep the success message and filters while updating the queue counters.
  const retainQueues = change === 'queue-sync' && section.value === 'queues';
  loading.value = !retainQueues;
  failed.value = false;
  if (!retainQueues) data.value = null;
  if (!currentUser.value?.id) {
    data.value = null;
    failed.value = true;
    loading.value = false;
    return;
  }
  try {
    const response = await API.administration(accountId.value);
    if (generation !== version) return;
    const responseAccount = response.data.account_id;
    if (
      responseAccount !== undefined &&
      String(responseAccount) !== String(accountId.value)
    ) {
      data.value = null;
      failed.value = true;
      return;
    }
    data.value = response.data;
  } catch {
    if (generation === version) {
      data.value = null;
      failed.value = true;
    }
  } finally {
    if (generation === version) loading.value = false;
  }
};
watch(contextKey, load, { immediate: true });
onBeforeUnmount(() => {
  generation += 1;
  data.value = null;
});
</script>

<template>
  <div
    class="min-h-full min-w-0 space-y-5 px-3 py-3 text-[#070f50] sm:px-5 xl:px-6 dark:text-blue-50"
    data-control-desk
  >
    <header>
      <div class="space-y-3">
        <div class="flex flex-wrap items-center justify-between gap-1">
          <div
            class="flex flex-wrap items-center gap-1 text-xs font-semibold text-[#0c43bb] sm:gap-2 sm:text-sm dark:text-blue-200"
          >
            <RouterLink
              v-if="section"
              :to="{
                name: 'jrc_contact_center_control_desk',
                params: { accountId },
                query: route.query,
              }"
              class="inline-flex items-center gap-1 hover:underline"
              ><Icon icon="i-lucide-chevron-left" class="size-4" />{{
                t('JRC_CONTACT_CENTER.NAV.CONTROL_DESK')
              }}</RouterLink
            ><span v-else>{{ t('JRC_CONTACT_CENTER.NAV.CONTROL_DESK') }}</span>
            <Icon icon="i-lucide-chevron-right" class="size-4" />
            <RouterLink
              v-if="data && !data.desk_only"
              :to="{
                name: 'jrc_contact_center_cockpit',
                params: { accountId },
                query: route.query,
              }"
              class="hover:underline"
              >{{ desk('NAV') }}</RouterLink
            >
            <span v-else>{{ desk('NAV') }}</span>
            <Icon icon="i-lucide-chevron-right" class="size-4" />
            <span
              aria-current="page"
              class="text-[#081737] dark:text-blue-50"
              >{{ desk('ADMIN') }}</span
            >
          </div>
          <div
            class="flex flex-wrap items-center gap-3 text-xs font-medium text-[#304e85] dark:text-blue-100"
          >
            <time v-if="observedAt" :datetime="observedAt">{{
              t('JRC_CONTACT_CENTER.DESK_HOME.UPDATED', { time: localTime })
            }}</time>
            <button
              type="button"
              class="inline-flex items-center gap-1 rounded-lg border border-blue-200 bg-white px-2.5 py-1.5 text-blue-800 shadow-sm hover:bg-blue-50 dark:border-blue-800 dark:bg-[#142443] dark:text-blue-100"
              :disabled="loading"
              @click="load"
            >
              <Icon
                icon="i-lucide-refresh-cw"
                class="size-4"
                :class="loading && 'animate-spin'"
              />
              {{ t('JRC_CONTACT_CENTER.COMMON.REFRESH') }}
            </button>
            <button
              v-if="data?.provider"
              type="button"
              class="inline-flex items-center gap-1 hover:underline"
              :aria-expanded="showDetails"
              @click="showDetails = !showDetails"
            >
              <Icon icon="i-lucide-info" class="size-4" />
              {{ desk('DETAILS') }}
            </button>
          </div>
        </div>
        <div class="flex items-center gap-3 sm:gap-4">
          <div
            class="grid size-12 shrink-0 place-items-center rounded-2xl bg-gradient-to-br from-[#078aff] via-[#0557f8] to-[#0020be] text-white shadow-lg shadow-blue-700/30 sm:size-[76px]"
          >
            <Icon
              :icon="
                icons[section] ||
                (section ? 'i-lucide-settings' : 'i-lucide-headset')
              "
              class="size-7 sm:size-11"
            />
          </div>
          <div class="min-w-0">
            <h1
              class="m-0 text-xl font-extrabold leading-tight tracking-tight text-[#06124e] sm:text-2xl xl:text-[32px] dark:text-blue-50"
            >
              {{ sectionTitle }}
            </h1>
            <p class="mb-0 mt-1 text-sm font-medium sm:text-base">
              {{
                selected || sectionOverview
                  ? t(`JRC_CONTACT_CENTER.ADMIN.CARDS.${section}.DESCRIPTION`)
                  : desk('INTRO')
              }}
            </p>
          </div>
        </div>
        <ControlDeskSummary
          v-if="!section && data?.provider && !data.desk_only"
          :account-id="accountId"
          :context="data"
        />
      </div>
      <div
        :class="
          showDetails
            ? 'mt-3 flex flex-wrap items-center gap-x-4 gap-y-1'
            : 'sr-only'
        "
      >
        <p class="m-0 text-sm text-n-amber-12" role="status">
          {{ t('JRC_CONTACT_CENTER.ADMIN.PROVIDER_PENDING') }}
        </p>
        <p
          v-if="data?.provider"
          class="m-0 text-sm text-n-slate-11"
          data-provider-state
        >
          {{
            data.provider.configured
              ? t('JRC_CONTACT_CENTER.ADMIN.CONNECTION_SAVED')
              : t('JRC_CONTACT_CENTER.ADMIN.CONNECTION_MISSING')
          }}
        </p>
        <p
          v-if="data?.provider?.last_sync_at"
          class="m-0 break-words text-xs text-n-slate-11"
        >
          {{ t('JRC_CONTACT_CENTER.ADMIN.LAST_SYNC') }}:
          {{ data.provider.last_sync_at }}
        </p>
        <p v-if="data?.provider?.last_error" class="m-0 text-sm text-n-ruby-11">
          {{ t('JRC_CONTACT_CENTER.ADMIN.SYNC_ERROR') }}
        </p>
        <p
          v-if="observedAt"
          class="m-0 break-words text-xs text-n-slate-11"
          data-admin-observed-at
        >
          {{ t('JRC_CONTACT_CENTER.NATIVE_PABX.OBSERVED_UTC') }}
          <time :datetime="observedAt">{{ observedAt }}</time>
        </p>
      </div>
    </header>

    <p v-if="loading" role="status" class="text-sm text-n-slate-11">
      {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
    </p>
    <p
      v-else-if="failed"
      role="alert"
      class="rounded-xl border border-n-ruby-6 p-4 text-n-ruby-11"
    >
      {{ t('JRC_CONTACT_CENTER.COMMON.ERROR') }}
    </p>
    <template v-else-if="data">
      <RouterLink
        v-if="section"
        :to="{
          name: 'jrc_contact_center_control_desk',
          params: { accountId },
          query: route.query,
        }"
        class="inline-block rounded-lg border border-blue-200 bg-n-solid-2 px-3 py-2 text-sm font-medium text-n-blue-11"
      >
        {{ t('JRC_CONTACT_CENTER.ADMIN.BACK') }}
      </RouterLink>
      <RouterLink
        v-if="section === 'ivr' && data.capabilities.configure"
        :to="{
          name: 'jrc_contact_center_ivr',
          params: { accountId },
          query: deskQuery(route),
        }"
        class="inline-flex rounded-lg border border-n-blue-6 bg-n-blue-2 px-3 py-2 text-sm text-n-blue-11"
        data-native-ivr-drafts
      >
        {{ t('JRC_CONTACT_CENTER.LOCAL_IVR.TITLE') }}
      </RouterLink>
      <div
        v-if="!section"
        class="grid min-w-0 gap-2.5 rounded-3xl bg-white/30 min-[360px]:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5 dark:bg-transparent"
      >
        <component
          :is="card || navigable ? 'RouterLink' : 'article'"
          v-for="{ key, card, navigable } in overviewCards"
          :key="key"
          v-bind="
            card || navigable
              ? { to: destination(key) }
              : { 'aria-disabled': 'true' }
          "
          :data-card="key"
          class="group relative flex min-w-0 flex-col gap-1 rounded-2xl border border-[#b6ceff] border-b-[#6799fa] bg-gradient-to-br from-white via-[#f9fbff] to-[#e9f1ff] px-3 py-3 !text-[#070f50] shadow-[0_3px_7px_#174fc533] sm:min-h-[138px] 2xl:px-5 dark:border-blue-800 dark:from-[#152a50] dark:via-[#132643] dark:to-[#10213f] dark:!text-blue-50"
          :title="t(`JRC_CONTACT_CENTER.ADMIN.CARDS.${key}.DESCRIPTION`)"
          :class="{
            'transition hover:border-blue-500 hover:shadow-lg focus-visible:ring-2 focus-visible:ring-blue-600':
              card || navigable,
          }"
        >
          <div
            class="mb-0.5 flex items-center justify-between text-[#0059ff] dark:text-blue-300"
          >
            <Icon :icon="icons[key]" class="size-9 shrink-0 2xl:size-10" />
            <Icon
              v-if="card || navigable"
              icon="i-lucide-chevron-right"
              class="size-5 shrink-0 text-[#031057] dark:text-blue-100"
            />
          </div>
          <h2
            class="m-0 min-w-0 break-words text-lg font-extrabold leading-tight tracking-tight 2xl:text-[21px]"
          >
            {{
              key === 'pabx'
                ? desk('PABX')
                : t(`JRC_CONTACT_CENTER.ADMIN.CARDS.${key}.NAME`)
            }}
          </h2>
          <p class="m-0 text-sm leading-tight 2xl:text-base 2xl:leading-[1.16]">
            {{
              icons[key]
                ? desk('CARDS.' + key)
                : t(`JRC_CONTACT_CENTER.ADMIN.CARDS.${key}.DESCRIPTION`)
            }}
          </p>
          <div
            v-if="card && card.count !== null && !card.count_error"
            class="absolute right-10 top-5 max-w-[44%] truncate rounded-full bg-blue-50 px-2 text-sm text-blue-900 dark:bg-blue-900 dark:text-white"
            :title="countLabels[key]"
          >
            <span class="text-xl font-bold">{{ card.count }}</span>
            <span v-if="countLabels[key]" class="sr-only" data-card-count-label>
              {{ countLabels[key] }}
            </span>
          </div>
          <p
            v-if="card?.count_error"
            role="alert"
            class="break-words text-xs text-n-ruby-11"
            data-card-count-error
          >
            {{ t('JRC_CONTACT_CENTER.ADMIN.COUNTER_UNAVAILABLE') }}
          </p>
          <span
            v-if="card && showCatalogSync(data, key)"
            class="mt-auto inline-flex items-center gap-1 text-xs font-medium text-blue-800 dark:text-blue-200"
            data-card-sync
          >
            <span class="i-lucide-refresh-cw size-3" aria-hidden="true" />
            {{ t('JRC_CONTACT_CENTER.PABX_CATALOG.TITLE') }}
          </span>
          <span
            v-else-if="card"
            :class="
              (card.local_state || card.state) === 'available'
                ? 'sr-only'
                : 'mt-auto text-xs font-medium text-blue-800 dark:text-blue-200'
            "
            data-card-state
            >{{ stateLabels[card.local_state || card.state] }}</span
          >
          <span v-else-if="navigable" class="mt-auto text-xs text-n-blue-11">
            {{ t('JRC_CONTACT_CENTER.ADMIN.OPEN_SECTION') }}
          </span>
          <span
            v-else
            class="mt-auto flex items-center gap-1.5 text-xs text-n-slate-11"
            data-card-restricted
          >
            <Icon
              icon="i-lucide-lock"
              class="size-4 shrink-0"
              aria-hidden="true"
            />
            {{ t('JRC_CONTACT_CENTER.ADMIN.DENIED') }}
          </span>
        </component>
      </div>
      <p
        v-if="!section && !overviewCards.length"
        class="text-sm text-n-slate-11"
      >
        {{ t('JRC_CONTACT_CENTER.ADMIN.NO_CARDS') }}
      </p>
      <div
        v-if="!section && !data.desk_only"
        class="grid min-w-0 grid-cols-1 gap-4 lg:grid-flow-col lg:auto-cols-fr lg:grid-cols-none"
        data-admin-overview-panels
      >
        <RecentConfigurationActivity
          v-if="data.capabilities.configuration_audit"
          :key="contextKey"
          :account-id="accountId"
        />
        <AdministrationPendingAlerts
          :account-id="accountId"
          :context="data"
          :query="route.query"
        />
      </div>
      <OperatorDesk
        v-if="
          section === 'operator' &&
          selected &&
          !selected.desk_read &&
          data.operator
        "
        :key="contextKey"
        :account-id="accountId"
        :context="data"
      />
      <RoutingDraftWorkspace
        v-else-if="
          section === 'distribution' && selected && !selected.desk_read
        "
        :key="contextKey"
        :account-id="accountId"
        :context="data"
      />
      <AgentDesk
        v-else-if="
          section === 'agents' && selected && data.native_links?.access_editor
        "
        :key="contextKey"
        :account-id="accountId"
        :units="
          data.units.filter(unit => data.agent_unit_ids?.includes(unit.id))
        "
      />
      <AdministrationSection
        v-else-if="section && selected && section !== 'operator'"
        :key="`${accountId}:${section}`"
        :account-id="accountId"
        :card="selected"
        :context="data"
        @changed="load"
      />
      <section
        v-else-if="sectionOverview"
        class="min-w-0 space-y-4 rounded-2xl border border-blue-200 bg-n-solid-2 p-4 shadow-md sm:p-5 dark:border-blue-800"
        data-administration-section
        :data-section-overview="section"
      >
        <h2 class="text-xl font-semibold text-n-slate-12">
          {{ t(`JRC_CONTACT_CENTER.ADMIN.CARDS.${section}.NAME`) }}
        </h2>
        <p class="text-sm text-n-slate-11">
          {{ t(`JRC_CONTACT_CENTER.ADMIN.CARDS.${section}.DESCRIPTION`) }}
        </p>
        <RouterLink
          v-if="
            section === 'pabx' &&
            (data.capabilities.configure || data.capabilities.supervise)
          "
          :to="{
            name: 'jrc_contact_center_pabx_configuration',
            params: { accountId },
            query: deskQuery(route),
          }"
          class="inline-block rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
        >
          {{ t('JRC_CONTACT_CENTER.NATIVE_PABX.TITLE') }}
        </RouterLink>
        <p class="text-sm text-n-slate-11">
          {{ t('JRC_CONTACT_CENTER.ADMIN.SECTION_SCOPE') }}
        </p>
      </section>
      <ConfigurationAuditPage
        v-else-if="section === 'audit' && data.capabilities.audit"
        :key="`${accountId}:audit`"
        :account-id="accountId"
        :context="data"
      />
      <AdministrationSection
        v-else-if="section === 'events' && data.capabilities.control"
        :key="`${accountId}:events`"
        :account-id="accountId"
        :card="{ key: 'events', state: 'read_only' }"
        :context="data"
      />
      <p v-else-if="section" role="alert" class="text-sm text-n-ruby-11">
        {{ t('JRC_CONTACT_CENTER.ADMIN.DENIED') }}
      </p>
      <RouterLink
        v-if="
          !section &&
          (data.capabilities.configure || data.capabilities.supervise)
        "
        :to="{ name: 'jrc_contact_center_pabx', params: { accountId } }"
        class="inline-block rounded-lg border border-n-blue-6 px-4 py-2 text-sm text-n-blue-11"
      >
        {{ t('JRC_CONTACT_CENTER.BRD_LIVE.MONITOR') }}
      </RouterLink>
      <RouterLink
        v-if="!section && data.capabilities.reports"
        :to="{ name: 'jrc_contact_center_reports', params: { accountId } }"
        class="inline-block rounded-lg border border-n-blue-6 px-4 py-2 text-sm text-n-blue-11"
      >
        {{ t('JRC_CONTACT_CENTER.BRD_LIVE.REPORTS') }}
      </RouterLink>
      <RouterLink
        v-if="!section && data.capabilities.audit"
        :to="destination('audit')"
        class="inline-block rounded-lg border border-n-blue-6 px-4 py-2 text-sm text-n-blue-11"
      >
        {{ t('JRC_CONTACT_CENTER.ADMIN.AUDIT') }}
      </RouterLink>
      <RouterLink
        v-if="!section && data.capabilities.control"
        :to="destination('events')"
        class="inline-block rounded-lg border border-n-blue-6 px-4 py-2 text-sm text-n-blue-11"
      >
        {{ t('JRC_CONTACT_CENTER.ADMIN.EVENTS') }}
      </RouterLink>
    </template>
  </div>
</template>
