<script setup>
/* eslint-disable vue/no-bare-strings-in-template, @intlify/vue-i18n/no-raw-text */
import { computed, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useStore } from 'vuex';
import { useI18n } from 'vue-i18n';
import { managementAPI } from 'dashboard/api/crm';
import TeamPanel from '../../../jrcRelationship/TeamPanel.vue';
import { FEATURE_FLAGS } from 'dashboard/featureFlags';

const route = useRoute();
const store = useStore();
const { t } = useI18n();
const mode = ref('commercial');
const relationshipEnabled = computed(() =>
  store.getters['accounts/isFeatureEnabledonAccount'](
    route.params.accountId,
    FEATURE_FLAGS.JRC_RELATIONSHIP
  )
);
const rows = ref([]);
const loading = ref(false);
const error = ref('');
const startDate = ref('');
const endDate = ref('');
const search = ref('');
const refresh = ref(0);
const activeOnly = ref(false);
const direction = ref('');
const textSort = new Intl.Collator('pt-BR', { sensitivity: 'base' });
const isAdmin = computed(
  () => store.getters.getCurrentRole === 'administrator'
);
const filteredRows = computed(() =>
  rows.value.filter(row => {
    const matches = `${row.user.name} ${row.user.email}`
      .toLocaleLowerCase()
      .includes(search.value.trim().toLocaleLowerCase());
    const hasActivity = [
      'open_deals_count',
      'closed_won_count',
      'closed_lost_count',
      'overdue_activities_count',
      'stalled_deals_count',
    ].some(key => Number(row.metrics[key]) > 0);
    return matches && (!activeOnly.value || hasActivity);
  })
);
const rankedRows = computed(() =>
  [...filteredRows.value].sort((a, b) =>
    direction.value
      ? textSort.compare(a.user.name, b.user.name) *
        (direction.value === 'ascending' ? 1 : -1)
      : Number(b.metrics.won_revenue_cents || 0) -
        Number(a.metrics.won_revenue_cents || 0)
  )
);
const portfolio = computed(() =>
  [...filteredRows.value]
    .filter(row => Number(row.metrics.open_deals_count) > 0)
    .sort((a, b) => b.metrics.open_deals_count - a.metrics.open_deals_count)
);
const initials = user =>
  user.name
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map(part => part[0])
    .join('')
    .toUpperCase();
const rate = (won, lost) => ((100 * won) / Math.max(1, won + lost)).toFixed(1);
const totals = computed(() =>
  rows.value.reduce(
    (total, row) => {
      Object.keys(total).forEach(key => {
        total[key] += Number(row.metrics[key] || 0);
      });
      return total;
    },
    {
      open_deals_count: 0,
      closed_won_count: 0,
      closed_lost_count: 0,
      pipeline_value_cents: 0,
      won_revenue_cents: 0,
      overdue_activities_count: 0,
      stalled_deals_count: 0,
    }
  )
);
const money = value =>
  new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' }).format(
    Number(value || 0) / 100
  );
const summary = computed(() => [
  {
    label: t('CRM.LIST_LAYOUT.OPEN_DEALS'),
    value: totals.value.open_deals_count,
    icon: 'i-lucide-briefcase',
  },
  {
    label: t('CRM.TEAM_LAYOUT.WON'),
    value: totals.value.closed_won_count,
    icon: 'i-lucide-trophy',
  },
  {
    label: t('CRM.TEAM_METRICS.REVENUE'),
    value: money(totals.value.won_revenue_cents),
    icon: 'i-lucide-coins',
  },
  {
    label: t('CRM.TEAM_METRICS.CONVERSION'),
    value: `${rate(totals.value.closed_won_count, totals.value.closed_lost_count)}%`,
    icon: 'i-lucide-chart-no-axes-column',
  },
  {
    label: t('CRM.TEAM_METRICS.OVERDUE'),
    value: totals.value.overdue_activities_count,
    icon: 'i-lucide-calendar-clock',
    warning: true,
  },
  {
    label: t('CRM.TEAM_METRICS.STALLED'),
    value: totals.value.stalled_deals_count,
    icon: 'i-lucide-circle-pause',
    warning: true,
  },
]);

watch(
  [() => route.params.accountId, isAdmin, refresh, mode],
  async (_, __, onCleanup) => {
    let canceled = false;
    onCleanup(() => {
      canceled = true;
    });
    rows.value = [];
    error.value = '';
    loading.value = false;
    if (!isAdmin.value || mode.value !== 'commercial') return;
    loading.value = true;
    try {
      const { data } = await managementAPI.list({
        start_date: startDate.value || undefined,
        end_date: endDate.value || undefined,
      });
      if (!canceled) rows.value = data;
    } catch {
      if (!canceled) error.value = t('CRM.TEAM_METRICS.ERROR');
    } finally {
      if (!canceled) loading.value = false;
    }
  },
  { immediate: true }
);
</script>

<template>
  <div
    class="min-h-full space-y-4 bg-gradient-to-b from-n-blue-2 to-n-surface-1 p-4 sm:p-6"
  >
    <header class="flex items-start gap-3">
      <span
        class="grid size-11 shrink-0 place-items-center rounded-xl bg-n-blue-5 text-n-blue-11"
      >
        <i class="i-lucide-users-round size-5" aria-hidden="true" />
      </span>
      <div>
        <h2 class="text-xl font-bold text-n-slate-12 sm:text-2xl">
          {{ t('CRM.TEAM_LAYOUT.TITLE') }}
        </h2>
        <p class="text-sm text-n-slate-11">
          {{
            mode === 'commercial'
              ? t('CRM.TEAM_LAYOUT.COMMERCIAL_HINT')
              : t('CRM.TEAM_LAYOUT.RELATIONSHIP_HINT')
          }}
        </p>
      </div>
    </header>

    <p
      v-if="!isAdmin"
      role="status"
      class="rounded-xl border border-n-amber-6 bg-n-amber-3 p-3 text-sm"
    >
      {{ t('CRM.TEAM_METRICS.RESTRICTED') }}
    </p>
    <template v-else>
      <div
        class="flex flex-wrap items-end justify-between gap-3 rounded-xl border border-n-weak bg-n-solid-2 p-3"
      >
        <div
          v-if="relationshipEnabled"
          class="flex flex-wrap gap-1 rounded-lg border border-n-weak bg-n-blue-2 p-1"
        >
          <button
            type="button"
            :aria-pressed="mode === 'commercial'"
            class="rounded-md px-3 py-1.5 text-sm font-semibold"
            :class="
              mode === 'commercial'
                ? 'bg-n-brand text-white'
                : 'text-n-slate-11'
            "
            @click="mode = 'commercial'"
          >
            {{ t('RELATIONSHIP.COMMERCIAL') }}
          </button>
          <button
            type="button"
            :aria-pressed="mode === 'relationship'"
            class="rounded-md px-3 py-1.5 text-sm font-semibold"
            :class="
              mode === 'relationship'
                ? 'bg-n-brand text-white'
                : 'text-n-slate-11'
            "
            @click="mode = 'relationship'"
          >
            {{ t('RELATIONSHIP.CS_MODE') }}
          </button>
        </div>
        <form
          class="flex flex-wrap items-end gap-2 sm:ml-auto"
          @submit.prevent="refresh++"
        >
          <label class="text-xs font-medium">
            <span class="mb-1 block">{{ t('CRM.TEAM_METRICS.FROM') }}</span>
            <input
              v-model="startDate"
              type="date"
              :max="endDate || undefined"
              class="!mb-0 rounded-lg border border-n-weak bg-n-solid-2 p-2 text-sm"
            />
          </label>
          <label class="text-xs font-medium">
            <span class="mb-1 block">{{ t('CRM.TEAM_METRICS.TO') }}</span>
            <input
              v-model="endDate"
              type="date"
              :min="startDate || undefined"
              class="!mb-0 rounded-lg border border-n-weak bg-n-solid-2 p-2 text-sm"
            />
          </label>
          <button
            type="submit"
            :disabled="loading"
            class="inline-flex items-center gap-2 rounded-lg bg-n-brand px-3 py-2 text-sm font-semibold text-white"
          >
            <i class="i-lucide-filter size-4" aria-hidden="true" />{{
              t('CRM.TEAM_METRICS.REFRESH')
            }}
          </button>
        </form>
      </div>
      <template v-if="mode === 'relationship' && relationshipEnabled">
        <div class="flex justify-end">
          <input
            v-model="search"
            type="search"
            :aria-label="t('CRM.TEAM_LAYOUT.SEARCH_ANALYST')"
            :placeholder="t('CRM.TEAM_LAYOUT.SEARCH_ANALYST')"
            class="!mb-0 w-full rounded-lg border border-n-weak bg-n-solid-2 p-2 text-sm sm:!w-64"
          />
        </div>
        <TeamPanel
          compact
          :start-date="startDate"
          :end-date="endDate"
          :search="search"
          :refresh="refresh"
        />
      </template>
      <template v-else>
        <section
          v-if="!loading && !error && rows.length"
          class="grid grid-cols-[repeat(auto-fit,minmax(min(100%,9rem),1fr))] gap-3"
        >
          <article
            v-for="metric in summary"
            :key="metric.label"
            class="flex items-center gap-3 rounded-xl border p-3"
            :class="
              metric.warning
                ? 'border-n-amber-5 bg-n-amber-2'
                : 'border-n-teal-5 bg-n-teal-2'
            "
          >
            <span
              class="grid size-9 shrink-0 place-items-center rounded-lg"
              :class="
                metric.warning
                  ? 'bg-n-amber-4 text-n-amber-11'
                  : 'bg-n-teal-4 text-n-teal-11'
              "
            >
              <i :class="metric.icon" class="size-4" aria-hidden="true" />
            </span>
            <div>
              <p class="text-xs font-medium text-n-slate-11">
                {{ metric.label }}
              </p>
              <strong class="block text-lg tabular-nums text-n-slate-12">{{
                metric.value
              }}</strong>
            </div>
          </article>
        </section>

        <section
          class="overflow-hidden rounded-xl border border-n-weak bg-n-solid-2 shadow-sm"
        >
          <header
            class="flex flex-wrap items-center justify-between gap-3 border-b border-n-blue-5 bg-n-blue-2 px-4 py-3"
          >
            <h3 class="font-bold">{{ t('CRM.TEAM_LAYOUT.PERFORMANCE') }}</h3>
            <div class="flex flex-wrap items-center gap-3">
              <input
                v-model="search"
                type="search"
                :aria-label="t('CRM.TEAM_METRICS.SEARCH')"
                :placeholder="t('CRM.TEAM_METRICS.SEARCH')"
                class="!mb-0 !w-52 rounded-lg border border-n-weak bg-n-solid-2 p-2 text-sm"
              />
              <label class="inline-flex items-center gap-2 text-sm">
                <input v-model="activeOnly" type="checkbox" />
                {{ t('CRM.TEAM_LAYOUT.ACTIVE_ONLY') }}
              </label>
            </div>
          </header>
          <div class="overflow-x-auto">
            <table class="w-full min-w-[780px] text-sm">
              <thead class="bg-n-blue-3 text-xs font-semibold text-n-slate-12">
                <tr>
                  <th
                    scope="col"
                    class="px-4 py-2.5 text-left"
                    :aria-sort="direction || undefined"
                  >
                    <button
                      type="button"
                      class="inline-flex items-center gap-2"
                      @click="
                        direction =
                          direction === 'ascending' ? 'descending' : 'ascending'
                      "
                    >
                      {{ t('CRM.TEAM_LAYOUT.SELLER') }}
                      <span class="text-n-blue-11">{{
                        direction === 'descending' ? 'Z–A' : 'A–Z'
                      }}</span>
                    </button>
                  </th>
                  <th scope="col" class="p-2 text-right">
                    {{ t('CRM.LIST_LAYOUT.OPEN_DEALS') }}
                  </th>
                  <th scope="col" class="p-2 text-right">
                    {{ t('CRM.TEAM_LAYOUT.WON') }}
                  </th>
                  <th scope="col" class="p-2 text-right">
                    {{ t('CRM.TEAM_METRICS.REVENUE') }}
                  </th>
                  <th scope="col" class="p-2 text-right">
                    {{ t('CRM.TEAM_METRICS.CONVERSION') }}
                  </th>
                  <th scope="col" class="p-2 text-right">
                    {{ t('CRM.LIST_LAYOUT.OPEN_VALUE') }}
                  </th>
                  <th scope="col" class="p-2 text-right">
                    {{ t('CRM.TEAM_METRICS.OVERDUE') }}
                  </th>
                  <th scope="col" class="py-2 pl-2 pr-4 text-right">
                    {{ t('CRM.TEAM_METRICS.STALLED') }}
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-n-weak tabular-nums">
                <tr v-if="loading || error || !rankedRows.length">
                  <td
                    colspan="8"
                    role="status"
                    class="px-4 py-10 text-center text-n-slate-11"
                  >
                    {{
                      loading
                        ? t('CRM.TEAM_METRICS.LOADING')
                        : error || t('CRM.TEAM_METRICS.EMPTY')
                    }}
                  </td>
                </tr>
                <template v-else>
                  <tr
                    v-for="row in rankedRows"
                    :key="row.user.id"
                    class="hover:bg-n-blue-2"
                  >
                    <th
                      scope="row"
                      class="whitespace-nowrap px-4 py-2 text-left font-medium"
                    >
                      <span
                        class="mr-2 inline-grid size-7 place-items-center rounded-full bg-n-blue-4 text-xs font-semibold text-n-blue-11"
                        aria-hidden="true"
                        >{{ initials(row.user) }}</span
                      >{{ row.user.name }}
                    </th>
                    <td class="p-2 text-right">
                      {{ row.metrics.open_deals_count }}
                    </td>
                    <td class="p-2 text-right">
                      {{ row.metrics.closed_won_count }}
                    </td>
                    <td class="p-2 text-right">
                      {{ money(row.metrics.won_revenue_cents) }}
                    </td>
                    <td class="p-2 text-right">
                      <span class="inline-flex items-center gap-2"
                        >{{
                          Number(row.metrics.conversion_rate || 0).toFixed(1)
                        }}%<progress
                          :value="Number(row.metrics.conversion_rate || 0)"
                          max="100"
                          aria-hidden="true"
                          class="h-2 w-16 overflow-hidden rounded-full bg-n-blue-4 [&::-moz-progress-bar]:bg-n-teal-9 [&::-webkit-progress-bar]:bg-n-blue-4 [&::-webkit-progress-value]:bg-n-teal-9"
                      /></span>
                    </td>
                    <td class="p-2 text-right font-semibold text-n-blue-11">
                      {{ money(row.metrics.pipeline_value_cents) }}
                    </td>
                    <td class="p-2 text-right">
                      <span
                        :class="
                          row.metrics.overdue_activities_count
                            ? 'rounded-full bg-n-amber-3 px-2 py-1 font-semibold text-n-amber-11'
                            : ''
                        "
                        >{{ row.metrics.overdue_activities_count || 0 }}</span
                      >
                    </td>
                    <td class="py-2 pl-2 pr-4 text-right">
                      <span
                        :class="
                          row.metrics.stalled_deals_count
                            ? 'rounded-full bg-n-amber-3 px-2 py-1 font-semibold text-n-amber-11'
                            : ''
                        "
                        >{{ row.metrics.stalled_deals_count || 0 }}</span
                      >
                    </td>
                  </tr>
                </template>
              </tbody>
              <tfoot
                v-if="!loading && !error && rows.length"
                class="bg-n-teal-3 text-n-teal-11"
              >
                <tr class="font-semibold tabular-nums">
                  <th scope="row" class="px-4 py-2 text-left">
                    {{ t('CRM.TEAM_LAYOUT.TEAM_TOTAL') }}
                  </th>
                  <td class="p-2 text-right">{{ totals.open_deals_count }}</td>
                  <td class="p-2 text-right">{{ totals.closed_won_count }}</td>
                  <td class="p-2 text-right">
                    {{ money(totals.won_revenue_cents) }}
                  </td>
                  <td class="p-2 text-right">
                    {{
                      rate(totals.closed_won_count, totals.closed_lost_count)
                    }}%
                  </td>
                  <td class="p-2 text-right">
                    {{ money(totals.pipeline_value_cents) }}
                  </td>
                  <td class="p-2 text-right">
                    {{ totals.overdue_activities_count }}
                  </td>
                  <td class="py-2 pl-2 pr-4 text-right">
                    {{ totals.stalled_deals_count }}
                  </td>
                </tr>
              </tfoot>
            </table>
          </div>
        </section>

        <div
          v-if="!loading && !error && rows.length"
          class="grid gap-4 lg:grid-cols-2"
        >
          <section
            class="overflow-hidden rounded-xl border border-n-weak bg-n-solid-2"
          >
            <h3 class="bg-n-blue-2 px-4 py-3 font-bold">
              {{ t('CRM.TEAM_LAYOUT.FOLLOW_UP') }}
            </h3>
            <dl class="grid gap-2 p-4 text-sm">
              <div
                class="flex justify-between gap-3 rounded-lg bg-n-amber-2 px-3 py-2"
              >
                <dt>{{ t('CRM.TEAM_METRICS.OVERDUE') }}</dt>
                <dd class="font-semibold text-n-amber-11">
                  {{ totals.overdue_activities_count }}
                </dd>
              </div>
              <div
                class="flex justify-between gap-3 rounded-lg bg-n-amber-2 px-3 py-2"
              >
                <dt>{{ t('CRM.TEAM_METRICS.STALLED') }}</dt>
                <dd class="font-semibold text-n-amber-11">
                  {{ totals.stalled_deals_count }}
                </dd>
              </div>
              <div class="flex justify-between gap-3 px-3 py-2">
                <dt>{{ t('CRM.TEAM_METRICS.TICKET') }}</dt>
                <dd class="font-semibold">
                  {{
                    money(
                      totals.won_revenue_cents /
                        Math.max(1, totals.closed_won_count)
                    )
                  }}
                </dd>
              </div>
            </dl>
          </section>
          <section
            v-if="portfolio.length"
            class="overflow-hidden rounded-xl border border-n-weak bg-n-solid-2"
          >
            <h3 class="bg-n-blue-2 px-4 py-3 font-bold">
              {{ t('CRM.TEAM_LAYOUT.DISTRIBUTION') }}
            </h3>
            <ul class="space-y-2 p-4 text-sm">
              <li
                v-for="row in portfolio"
                :key="row.user.id"
                class="grid grid-cols-[minmax(6rem,1fr)_2fr_auto] items-center gap-3"
              >
                <span class="truncate">{{ row.user.name }}</span>
                <progress
                  :value="Number(row.metrics.open_deals_count)"
                  :max="Number(portfolio[0].metrics.open_deals_count)"
                  aria-hidden="true"
                  class="h-2 w-full overflow-hidden rounded-full bg-n-blue-4 [&::-moz-progress-bar]:bg-n-teal-9 [&::-webkit-progress-bar]:bg-n-blue-4 [&::-webkit-progress-value]:rounded-full [&::-webkit-progress-value]:bg-n-teal-9"
                />
                <strong class="tabular-nums">{{
                  row.metrics.open_deals_count
                }}</strong>
              </li>
            </ul>
          </section>
        </div>
      </template>
    </template>
  </div>
</template>
