<script setup>
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import { computed, ref, watch, reactive } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useStore } from 'vuex';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcRelationship';
import WithdrawalReadinessDialog from './WithdrawalReadinessDialog.vue';
import AnalystCapacityDialog from './AnalystCapacityDialog.vue';
import AnalystCadencesDialog from './AnalystCadencesDialog.vue';
import AnalystNativeResponsibilitiesDialog from './AnalystNativeResponsibilitiesDialog.vue';
import MetricsPanel from './MetricsPanel.vue';
import MetricDrilldownPanel from './MetricDrilldownPanel.vue';
import {
  message,
  money as formatMoney,
  date as formatDate,
  inputClass,
  buttonClass,
} from './definitions';
const props = defineProps({
  startDate: String,
  endDate: String,
  search: { type: String, default: '' },
  refresh: Number,
  compact: Boolean,
});
const route = useRoute();
const router = useRouter();
const store = useStore();
const { t } = useI18n();
const rows = ref([]);
const metrics = ref(null);
const showAllMetrics = ref(!props.compact);
const showAllColumns = ref(!props.compact);
const descending = ref(false);
const sortNames = new Intl.Collator('pt-BR', { sensitivity: 'base' });
const orderedRows = computed(() =>
  [...rows.value].sort(
    (a, b) =>
      sortNames.compare(a.user.name, b.user.name) * (descending.value ? -1 : 1)
  )
);
const drilldown = ref(null);
const error = ref('');
const busy = ref(false);
const metadata = ref(null);
const localRefresh = ref(0);
const withdrawalUser = ref('');
const withdrawalAnalyst = ref(null);
const capacityAnalyst = ref(null);
const cadenceAnalyst = ref(null);
const nativeAnalyst = ref(null);
const cadenceRefresh = ref(false);
const closeCadences = () => {
  cadenceAnalyst.value = null;
  if (cadenceRefresh.value) {
    cadenceRefresh.value = false;
    localRefresh.value += 1;
  }
};
const filters = reactive({
  segment_id: '',
  product_id: '',
  business_unit_id: '',
  complexity: '',
});
let activeController;
const query = () => ({
  customer_segment_id: route.query.customer_segment_id || undefined,
  ...Object.fromEntries(
    Object.entries(filters).filter(([, value]) => value !== '')
  ),
  from: props.startDate || undefined,
  to: props.endDate || undefined,
  agent_q: props.search.trim() || undefined,
});
const inspectMetric = async (metric, page = 1) => {
  const requested = typeof metric === 'object' ? metric : { metric };
  const controller = activeController;
  try {
    const { data } = await API.drilldown(
      route.params.accountId,
      { ...query(), ...requested, page },
      { signal: controller.signal }
    );
    if (!controller.signal.aborted) drilldown.value = data;
  } catch (err) {
    if (!controller.signal.aborted) error.value = message(err);
  }
};
const filterPortfolio = filter =>
  router.push({
    name: 'jrc_relationship_portfolio',
    params: route.params,
    query: {
      ...query(),
      mode: filter.renewal_days ? 'renewals' : undefined,
      renewal_days: filter.renewal_days,
      band: filter.band,
      factor: filter.factor,
      factor_direction: filter.direction,
    },
  });
const keys = [
  'customers',
  'mrr_cents',
  'health_average',
  'at_risk',
  'renewals_60',
  'overdue_actions',
  'overdue_activities',
  'waiting_customer_actions',
  'waiting_finance_actions',
  'churned',
  'retained',
  'retention_rate',
  'expansion_potential_cents',
  'expansion_won_cents',
  'without_contact',
  'nps',
  'csat',
  'first_action_minutes',
];
const essentialColumns = [
  'customers',
  'overdue_actions',
  'without_contact',
  'renewals_60',
  'csat',
  'at_risk',
];
const visibleColumns = computed(() =>
  showAllColumns.value
    ? [
        ...essentialColumns,
        ...keys.filter(key => !essentialColumns.includes(key)),
      ]
    : essentialColumns
);
watch(
  [
    () => route.params.accountId,
    () => store.getters.getCurrentUserID,
    () =>
      JSON.stringify([
        store.getters.getCurrentRole,
        store.getters.getCurrentUser?.accounts?.map(accountMembershipAccess),
      ]),
    () => props.refresh,
    () => localRefresh.value,
    () => props.startDate,
    () => props.endDate,
    () => props.search,
    () => route.query.customer_segment_id,
  ],
  async (_, __, cleanup) => {
    const controller = new AbortController();
    activeController = controller;
    cleanup(() => controller.abort());
    rows.value = [];
    withdrawalAnalyst.value = null;
    capacityAnalyst.value = null;
    cadenceAnalyst.value = null;
    nativeAnalyst.value = null;
    cadenceRefresh.value = false;
    withdrawalUser.value = '';
    metadata.value = null;
    metrics.value = null;
    drilldown.value = null;
    error.value = '';
    busy.value = true;
    try {
      const params = query();
      const results = await Promise.all([
        API.metadata(route.params.accountId, { signal: controller.signal }),
        API.team(route.params.accountId, params, {
          signal: controller.signal,
        }),
        API.dashboard(route.params.accountId, params, {
          signal: controller.signal,
        }),
      ]);
      if (!controller.signal.aborted) {
        metadata.value = results[0].data;
        rows.value = results[1].data.payload;
        metrics.value = results[2].data;
      }
    } catch (err) {
      if (!controller.signal.aborted) error.value = message(err);
    } finally {
      if (!controller.signal.aborted) busy.value = false;
    }
  },
  { immediate: true }
);
const money = value => formatMoney(value, metadata.value?.formatting);
const priorities = ['at_risk', 'without_contact', 'overdue_actions'];
const upcoming = computed(() =>
  (metrics.value?.priority_actions || [])
    .filter(action => Date.parse(action.due_at) >= Date.now())
    .sort((a, b) => Date.parse(a.due_at) - Date.parse(b.due_at))
);
</script>

<template>
  <section class="space-y-4 overflow-auto">
    <p
      v-if="busy"
      role="status"
    >
      {{ t('RELATIONSHIP.LOADING') }}
    </p>
    <p
      v-if="error"
      role="alert"
      class="text-n-ruby-11"
    >
      {{ error }}
    </p>
    <details
      v-if="metadata"
      :open="!compact"
      class="rounded-xl border border-n-weak bg-n-solid-2"
    >
      <summary
        class="cursor-pointer px-3 py-2 text-sm font-semibold text-n-blue-11"
      >
        {{ t('CRM.DIRECTORY.MORE_FILTERS') }}
      </summary>
      <form
        class="flex flex-wrap items-end gap-3 border-t border-n-weak p-3"
        @submit.prevent="localRefresh += 1"
      >
        <label
          v-for="key in ['segment_id', 'product_id', 'business_unit_id']"
          :key="key"
          class="text-xs"
          >{{ t(`RELATIONSHIP.FIELDS.${key}`)
          }}<select
            v-model="filters[key]"
            :class="inputClass"
          >
            <option value="">{{ t('RELATIONSHIP.ALL') }}</option>
            <option
              v-for="item in metadata[
                {
                  segment_id: 'segments',
                  product_id: 'products',
                  business_unit_id: 'units',
                }[key]
              ] || []"
              :key="item[0]"
              :value="item[0]"
            >
              {{ item[1] }}
            </option>
          </select></label
        >
        <label class="text-xs"
          >{{ t('RELATIONSHIP.FIELDS.complexity')
          }}<input
            v-model="filters.complexity"
            :class="inputClass" /></label
        ><button
          type="submit"
          :class="buttonClass"
          :disabled="busy"
        >
          {{ t('RELATIONSHIP.FILTER') }}
        </button>
      </form>
    </details>
    <div
      v-if="metrics"
      class="flex justify-end"
    >
      <button
        type="button"
        class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm font-semibold text-n-blue-11"
        :aria-pressed="showAllMetrics"
        @click="showAllMetrics = !showAllMetrics"
      >
        {{
          showAllMetrics
            ? t('CRM.TEAM_LAYOUT.FEWER_INDICATORS')
            : t('CRM.TEAM_LAYOUT.MORE_INDICATORS')
        }}
      </button>
    </div>
    <MetricsPanel
      v-if="metrics"
      :mode="showAllMetrics ? 'all' : 'team'"
      :metrics="metrics"
      :metadata="metadata"
      inspect
      @inspect="inspectMetric"
      @filter="filterPortfolio"
    />
    <MetricDrilldownPanel
      v-if="drilldown"
      :data="drilldown"
      :metadata="metadata"
      @close="drilldown = null"
      @page="
        inspectMetric({ metric: drilldown.metric, day: drilldown.day }, $event)
      "
    />
    <div
      v-if="rows.length"
      class="overflow-hidden rounded-xl border border-n-weak bg-n-solid-2 shadow-sm"
    >
      <header
        class="flex flex-wrap items-center justify-between gap-3 border-b border-n-blue-5 bg-n-blue-2 px-4 py-3"
      >
        <h3 class="font-bold text-n-slate-12">
          {{ t('CRM.TEAM_LAYOUT.ANALYST_PORTFOLIO') }}
        </h3>
        <button
          type="button"
          class="rounded-lg border border-n-blue-6 px-3 py-1.5 text-sm font-semibold text-n-blue-11"
          :aria-pressed="showAllColumns"
          @click="showAllColumns = !showAllColumns"
        >
          {{
            showAllColumns
              ? t('CRM.TEAM_LAYOUT.FEWER_COLUMNS')
              : t('CRM.TEAM_LAYOUT.MORE_COLUMNS')
          }}
        </button>
      </header>
      <div class="overflow-x-auto">
        <table class="w-full min-w-[760px] text-left text-sm">
          <thead class="bg-n-blue-3 text-xs font-semibold text-n-slate-12">
            <tr>
              <th
                class="p-3"
                :aria-sort="descending ? 'descending' : 'ascending'"
              >
                <button
                  type="button"
                  class="inline-flex items-center gap-1.5"
                  @click="descending = !descending"
                >
                  {{ t('RELATIONSHIP.FIELDS.owner_id') }}
                  <span class="text-n-blue-11">{{
                    descending ? 'Z–A' : 'A–Z'
                  }}</span>
                </button>
              </th>
              <th
                v-for="key in visibleColumns"
                :key="key"
                class="p-3"
              >
                {{ t(`RELATIONSHIP.METRICS.${key}`) }}
              </th>
              <th
                scope="col"
                class="p-3"
              >
                {{ t('CRM.HOMOLOGATION.ACTIONS') }}
              </th>
            </tr>
          </thead>
          <tbody class="divide-y divide-n-weak">
            <tr
              v-for="row in orderedRows"
              :key="row.user.id"
              class="hover:bg-n-blue-2"
            >
              <td class="p-3 font-semibold">
                <span class="inline-flex items-center gap-2 whitespace-nowrap">
                  <span
                    class="grid size-7 shrink-0 place-items-center rounded-full bg-n-blue-4 text-xs text-n-blue-11"
                    aria-hidden="true"
                    >{{ row.user.name.slice(0, 2).toUpperCase() }}</span
                  >
                  {{ row.user.name }}
                </span>
              </td>
              <td
                v-for="key in visibleColumns"
                :key="key"
                class="p-3"
              >
                {{
                  key.endsWith('_cents')
                    ? money(row.metrics[key])
                    : (row.metrics[key] ?? '—')
                }}
              </td>
              <td class="p-3">
                <button
                  type="button"
                  class="whitespace-nowrap"
                  :class="buttonClass"
                  @click="capacityAnalyst = row.user.id"
                >
                  {{ t('RELATIONSHIP.CAPACITY.CURRENT_OPEN') }}
                </button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
    <form
      data-testid="withdrawal-entry"
      class="flex flex-wrap items-end gap-2 rounded-xl border border-n-blue-5 bg-n-blue-2 p-3"
      @submit.prevent="withdrawalAnalyst = Number(withdrawalUser)"
    >
      <label class="min-w-0 text-sm">
        {{ t('RELATIONSHIP.WITHDRAWAL.ANALYST') }}
        <select
          v-model="withdrawalUser"
          data-testid="withdrawal-analyst"
          required
          :class="inputClass"
        >
          <option value="">{{ t('RELATIONSHIP.SELECT') }}</option>
          <option
            v-for="owner in metadata?.owners || []"
            :key="owner[0]"
            :value="owner[0]"
          >
            {{ owner[1] }}
          </option>
        </select>
      </label>
      <button
        type="submit"
        :class="buttonClass"
        :disabled="!withdrawalUser || busy"
      >
        {{ t('RELATIONSHIP.WITHDRAWAL.REVIEW') }}
      </button>
      <button
        type="button"
        data-testid="analyst-capacity-open"
        :class="buttonClass"
        :disabled="!withdrawalUser || busy"
        @click="capacityAnalyst = Number(withdrawalUser)"
      >
        {{ t('RELATIONSHIP.CAPACITY.CURRENT_OPEN') }}
      </button>
      <button
        type="button"
        data-testid="analyst-cadences-open"
        :class="buttonClass"
        :disabled="!withdrawalUser || busy"
        @click="cadenceAnalyst = Number(withdrawalUser)"
      >
        {{ t('RELATIONSHIP.CADENCE_TEAM.OPEN') }}
      </button>
      <button
        type="button"
        data-testid="analyst-native-open"
        :class="buttonClass"
        :disabled="!withdrawalUser || busy"
        @click="nativeAnalyst = Number(withdrawalUser)"
      >
        {{ t('RELATIONSHIP.NATIVE_RESPONSIBILITIES.OPEN') }}
      </button>
    </form>
    <div
      v-if="metrics && compact"
      class="grid gap-4 lg:grid-cols-2"
    >
      <section
        class="overflow-hidden rounded-xl border border-n-weak bg-n-solid-2"
      >
        <h3
          class="flex items-center gap-2 bg-n-blue-3 px-4 py-3 font-bold text-n-slate-12"
        >
          <i
            class="i-lucide-target size-4 text-n-blue-11"
            aria-hidden="true"
          />
          {{ t('CRM.TEAM_LAYOUT.RELATIONSHIP_PRIORITIES') }}
        </h3>
        <div class="space-y-2 p-3">
          <button
            v-for="key in priorities"
            :key="key"
            type="button"
            :disabled="metrics[key] == null"
            class="flex w-full items-center gap-2 rounded-lg bg-n-amber-2 px-3 py-2 text-left text-sm hover:bg-n-amber-3 disabled:opacity-60"
            @click="inspectMetric(key)"
          >
            <strong class="text-n-amber-11">{{ metrics[key] ?? '—' }}</strong>
            {{ t(`RELATIONSHIP.METRICS.${key}`) }}
            <i
              class="i-lucide-chevron-right ml-auto size-4"
              aria-hidden="true"
            />
          </button>
        </div>
      </section>
      <section
        class="overflow-hidden rounded-xl border border-n-weak bg-n-solid-2"
      >
        <h3
          class="flex items-center gap-2 bg-n-blue-3 px-4 py-3 font-bold text-n-slate-12"
        >
          <i
            class="i-lucide-calendar-days size-4 text-n-blue-11"
            aria-hidden="true"
          />
          {{ t('CRM.TEAM_LAYOUT.UPCOMING_ACTIONS') }}
        </h3>
        <ul
          v-if="upcoming.length"
          class="divide-y divide-n-weak text-sm"
        >
          <li
            v-for="action in upcoming"
            :key="action.id"
            class="flex items-center justify-between gap-3 px-4 py-2"
          >
            <RouterLink
              class="min-w-0 text-n-blue-11 hover:underline"
              :to="{
                name: 'jrc_relationship_customers',
                params: route.params,
                query: {
                  assignment_id: action.assignment_id,
                  customer_segment_id: route.query.customer_segment_id,
                },
              }"
            >
              <span class="block truncate font-semibold">{{
                action.customer
              }}</span>
              <span class="block truncate text-n-slate-11">{{
                action.reason
              }}</span>
            </RouterLink>
            <time
              class="shrink-0 text-xs text-n-slate-11"
              :datetime="action.due_at"
              >{{ formatDate(action.due_at, metadata?.formatting) }}</time
            >
          </li>
        </ul>
        <p
          v-else
          class="p-4 text-sm text-n-slate-11"
        >
          {{ t('CRM.TEAM_LAYOUT.NO_UPCOMING_ACTIONS') }}
        </p>
      </section>
    </div>
    <p
      v-if="!busy && !error && !rows.length"
      class="text-sm text-n-slate-11"
    >
      {{ t('RELATIONSHIP.EMPTY') }}
    </p>
  </section>
  <WithdrawalReadinessDialog
    v-if="withdrawalAnalyst"
    :analyst-id="withdrawalAnalyst"
    @close="withdrawalAnalyst = null"
  />
  <AnalystCapacityDialog
    v-if="capacityAnalyst"
    :analyst-id="capacityAnalyst"
    @close="capacityAnalyst = null"
  />
  <AnalystCadencesDialog
    v-if="cadenceAnalyst"
    :analyst-id="cadenceAnalyst"
    :formatting="metadata?.formatting || {}"
    @close="closeCadences"
    @changed="cadenceRefresh = true"
  />
  <AnalystNativeResponsibilitiesDialog
    v-if="nativeAnalyst"
    :analyst-id="nativeAnalyst"
    :formatting="metadata?.formatting || {}"
    @close="nativeAnalyst = null"
  />
</template>
