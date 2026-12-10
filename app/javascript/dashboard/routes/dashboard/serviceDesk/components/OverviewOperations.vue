<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import Panel from './ServiceDeskPanel.vue';
import { v2Labels } from '../helpers/v2Labels';

const props = defineProps({
  data: { type: Object, required: true },
  canViewTickets: Boolean,
  canViewSla: Boolean,
});
const emit = defineEmits(['navigate']);
const { t, locale } = useI18n();
const labels = computed(() => v2Labels(t));
const label = key => t(`JRC_SERVICE_DESK.MANAGEMENT_OVERVIEW.${key}`);
const number = computed(
  () => new Intl.NumberFormat(locale.value.replace('_', '-'))
);
const dates = computed(
  () =>
    new Intl.DateTimeFormat(locale.value.replace('_', '-'), {
      day: '2-digit',
      month: '2-digit',
      timeZone: 'UTC',
    })
);
const date = value => dates.value.format(new Date(`${value}T00:00:00Z`));
const dateAxis = computed(() =>
  props.data.evolution.filter(
    (_, index, days) =>
      index === days.length - 1 ||
      index % Math.max(1, Math.ceil(days.length / 5)) === 0
  )
);
const showResolved = computed(() =>
  props.data.evolution.some(row => row.resolved !== undefined)
);
const gridMaximum = computed(() => {
  const max = Math.max(
    1,
    ...props.data.evolution.flatMap(row => [row.count, row.resolved ?? 0])
  );
  const step = Math.max(1, 10 ** Math.floor(Math.log10(max)) / 2);
  return Math.ceil(max / (4 * step)) * 4 * step;
});
const points = computed(() => {
  const rows = props.data.evolution;
  const first = Date.parse(rows[0]?.date);
  const range = Date.parse(rows.at(-1)?.date) - first;
  return rows.map(row => ({
    ...row,
    x: range > 0 ? 24 + ((Date.parse(row.date) - first) / range) * 452 : 250,
    openedY: 132 - (row.count / gridMaximum.value) * 108,
    resolvedY: 132 - ((row.resolved ?? 0) / gridMaximum.value) * 108,
  }));
});
const line = key =>
  points.value.map(point => `${point.x},${point[key]}`).join(' ');
const categories = computed(() => props.data.top_categories.slice(0, 5));
const customers = computed(() => props.data.top_customers);
const categoryMax = computed(() =>
  Math.max(1, ...categories.value.map(row => row.count))
);
const customerMax = computed(() =>
  Math.max(1, ...(customers.value ?? []).map(row => row.count))
);
const agents = computed(() =>
  props.data.by_agent
    .filter(row => row.id)
    .sort((a, b) => b.count - a.count || (b.finished ?? 0) - (a.finished ?? 0))
    .slice(0, 5)
);
const unassigned = computed(
  () => props.data.by_agent.find(row => !row.id)?.count ?? 0
);
const accents = [
  'text-n-blue-9',
  'text-n-teal-9',
  'text-n-iris-9',
  'text-n-amber-9',
  'text-n-slate-9',
];
const showAgent = row =>
  emit('navigate', {
    name: 'tickets',
    query: {
      assignee_id: row.account_user_id,
      unit_id: row.unit_id,
      phase: 'active',
      status_id: undefined,
      assignment: undefined,
      mine: undefined,
    },
  });
</script>

<template>
  <div class="grid gap-3">
    <div class="grid gap-3 xl:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]">
      <Panel
        :title="label('evolution')"
        icon="i-lucide-chart-no-axes-combined"
        compact
      >
        <template #actions>
          <div class="flex flex-wrap gap-x-3 gap-y-1 text-xs">
            <span class="text-n-blue-11">{{ label('opened_series') }}</span>
            <span v-if="showResolved" class="text-n-teal-11">{{
              label('resolved_series')
            }}</span>
          </div>
        </template>
        <template v-if="points.length">
          <svg
            class="h-36 w-full text-n-slate-9 sm:h-44"
            viewBox="0 0 500 148"
            preserveAspectRatio="none"
            role="img"
            :aria-label="label('evolution')"
          >
            <line
              v-for="y in [24, 51, 78, 105, 132]"
              :key="y"
              x1="24"
              :y1="y"
              x2="476"
              :y2="y"
              stroke="currentColor"
              stroke-opacity=".22"
            />
            <text
              v-for="(y, index) in [24, 51, 78, 105, 132]"
              :key="y"
              x="21"
              :y="y + 3"
              text-anchor="end"
              fill="currentColor"
              font-size="7"
            >
              {{ number.format(gridMaximum * (1 - index / 4)) }}
            </text>
            <polyline
              :points="line('openedY')"
              fill="none"
              stroke="currentColor"
              stroke-width="2"
              class="text-n-blue-9"
            />
            <polyline
              v-if="showResolved"
              :points="line('resolvedY')"
              fill="none"
              stroke="currentColor"
              stroke-width="2"
              class="text-n-teal-9"
            />
            <circle
              v-for="point in points"
              :key="point.date"
              :cx="point.x"
              :cy="point.openedY"
              r="2"
              fill="currentColor"
              class="text-n-blue-9"
            >
              <title>
                {{ date(point.date) }} · {{ label('opened_series') }}
                {{ point.count }}
              </title>
            </circle>
            <circle
              v-for="point in showResolved ? points : []"
              :key="point.date"
              :cx="point.x"
              :cy="point.resolvedY"
              r="2"
              fill="currentColor"
              class="text-n-teal-9"
            >
              <title>
                {{ date(point.date) }} · {{ label('resolved_series') }}
                {{ point.resolved }}
              </title>
            </circle>
          </svg>
          <div
            class="flex justify-between gap-2 px-[4.8%] text-xs tabular-nums text-n-slate-11"
          >
            <span v-for="day in dateAxis" :key="day.date">{{
              date(day.date)
            }}</span>
          </div>
          <details class="mt-2 text-xs text-n-slate-11">
            <summary class="cursor-pointer">
              {{ t('JRC_SERVICE_DESK.REDESIGN_LIST.daily_counts') }}
            </summary>
            <div class="mt-2 grid gap-2 sm:grid-cols-2">
              <div v-for="point in points" :key="point.date">
                {{ date(point.date) }} · {{ label('opened_series') }}
                {{ point.count }}
                <span v-if="showResolved">
                  · {{ label('resolved_series') }} {{ point.resolved }}</span
                >
              </div>
            </div>
          </details>
        </template>
        <p v-else class="m-0 text-sm text-n-slate-11">
          {{ t('JRC_SERVICE_DESK.COMMON.no_records') }}
        </p>
      </Panel>
      <Panel
        :title="labels.supervisor.top_categories"
        icon="i-lucide-tags"
        compact
      >
        <p v-if="!categories.length" class="m-0 text-sm text-n-slate-11">
          {{ t('JRC_SERVICE_DESK.COMMON.no_records') }}
        </p>
        <ul v-else class="m-0 grid gap-3 p-0">
          <li
            v-for="(row, index) in categories"
            :key="row.id || 'uncategorized'"
            class="grid grid-cols-[minmax(0,1fr)_minmax(2rem,2fr)_auto] items-center gap-2 text-xs"
          >
            <button
              v-if="row.id && canViewTickets"
              type="button"
              class="break-words text-start text-n-blue-11 hover:underline"
              @click="
                emit('navigate', {
                  name: 'tickets',
                  query: { category_id: row.id },
                })
              "
            >
              {{ row.name }}
            </button>
            <span v-else class="break-words">{{
              row.name || t('JRC_SERVICE_DESK.REDESIGN_LIST.uncategorized')
            }}</span>
            <progress
              class="h-2.5 w-full appearance-none overflow-hidden rounded-full bg-n-slate-3 [&::-moz-progress-bar]:bg-current [&::-webkit-progress-bar]:bg-n-slate-3 [&::-webkit-progress-value]:rounded-full [&::-webkit-progress-value]:bg-current"
              :class="accents[index]"
              :max="categoryMax"
              :value="row.count"
              :aria-label="
                row.name || t('JRC_SERVICE_DESK.REDESIGN_LIST.uncategorized')
              "
            />
            <strong class="tabular-nums">{{ number.format(row.count) }}</strong>
          </li>
        </ul>
      </Panel>
    </div>
    <div class="grid gap-3 lg:grid-cols-3">
      <Panel
        :title="t('JRC_SERVICE_DESK.REDESIGN_LIST.workload')"
        icon="i-lucide-users"
        compact
      >
        <p v-if="!agents.length" class="m-0 text-xs text-n-slate-11">
          {{ t('JRC_SERVICE_DESK.COMMON.no_records') }}
        </p>
        <table v-else class="w-full text-start text-xs">
          <thead class="bg-n-slate-2 text-n-slate-11">
            <tr>
              <th scope="col" class="p-2 text-start">
                {{ t('JRC_SERVICE_DESK.FIELDS.assignee') }}
              </th>
              <th scope="col" class="p-2 text-end">
                {{ t('JRC_SERVICE_DESK.OPS.KPI.active') }}
              </th>
              <th scope="col" class="p-2 text-end">
                {{ t('JRC_SERVICE_DESK.OPS.KPI.resolved') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="row in agents"
              :key="row.id"
              class="border-b border-n-weak"
            >
              <th scope="row" class="p-2 text-start font-medium">
                <button
                  v-if="canViewTickets && row.account_user_id"
                  type="button"
                  class="text-start text-n-blue-11 hover:underline"
                  @click="showAgent(row)"
                >
                  {{ row.name }}
                </button>
                <span v-else>{{ row.name }}</span>
              </th>
              <td class="p-2 text-end tabular-nums text-n-blue-11">
                {{ number.format(row.count) }}
              </td>
              <td class="p-2 text-end tabular-nums text-n-teal-11">
                {{ row.finished == null ? '—' : number.format(row.finished) }}
              </td>
            </tr>
          </tbody>
        </table>
      </Panel>
      <Panel :title="label('top_customers')" icon="i-lucide-building-2" compact>
        <p v-if="!customers?.length" class="m-0 text-sm text-n-slate-11">
          {{
            t(
              customers
                ? 'JRC_SERVICE_DESK.COMMON.no_records'
                : 'JRC_SERVICE_DESK.COMMON.not_available'
            )
          }}
        </p>
        <ul v-else class="m-0 grid gap-3 p-0">
          <li
            v-for="(row, index) in customers"
            :key="row.id"
            class="grid grid-cols-[minmax(0,1fr)_minmax(2rem,1fr)_auto] items-center gap-2 text-xs"
          >
            <span class="break-words">{{ row.name }}</span>
            <progress
              class="h-2.5 w-full appearance-none overflow-hidden rounded-full bg-n-slate-3 [&::-moz-progress-bar]:bg-current [&::-webkit-progress-bar]:bg-n-slate-3 [&::-webkit-progress-value]:rounded-full [&::-webkit-progress-value]:bg-current"
              :class="accents[index]"
              :max="customerMax"
              :value="row.count"
              :aria-label="row.name"
            />
            <strong class="tabular-nums">{{ number.format(row.count) }}</strong>
          </li>
        </ul>
      </Panel>
      <Panel :title="label('attention')" icon="i-lucide-triangle-alert" compact>
        <div class="grid gap-2 text-xs">
          <component
            :is="canViewSla && data.sla ? 'button' : 'div'"
            :type="canViewSla && data.sla ? 'button' : undefined"
            class="flex items-center gap-2 rounded-lg bg-n-ruby-3 p-2 text-start text-n-ruby-11"
            @click="canViewSla && data.sla && emit('navigate', { name: 'sla' })"
          >
            <span
              class="i-lucide-clock-alert size-4 shrink-0"
              aria-hidden="true"
            />
            <strong>{{
              data.sla ? number.format(data.sla.running_breached) : '—'
            }}</strong>
            <span>{{ label('breached_deadlines') }}</span>
          </component>
          <component
            :is="canViewTickets ? 'button' : 'div'"
            :type="canViewTickets ? 'button' : undefined"
            class="flex items-center gap-2 rounded-lg bg-n-amber-3 p-2 text-start text-n-amber-11"
            @click="
              canViewTickets &&
                emit('navigate', {
                  name: 'tickets',
                  query: {
                    assignment: 'unassigned',
                    phase: 'active',
                    status_id: undefined,
                    assignee_id: undefined,
                    mine: undefined,
                  },
                })
            "
          >
            <span
              class="i-lucide-user-round-x size-4 shrink-0"
              aria-hidden="true"
            />
            <strong>{{ number.format(unassigned) }}</strong
            ><span>{{ label('unassigned_active') }}</span>
          </component>
        </div>
      </Panel>
    </div>
  </div>
</template>
