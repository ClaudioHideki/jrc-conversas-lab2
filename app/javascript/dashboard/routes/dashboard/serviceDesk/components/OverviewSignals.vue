<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Panel from './ServiceDeskPanel.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import {
  capacityPresentation,
  recentTicketActivity,
} from '../helpers/dashboardPresentation';
import { formatTimestamp } from '../helpers/presentation';
const props = defineProps({
  kind: { type: String, required: true },
  data: { type: Object, default: null },
  tickets: { type: Array, default: () => [] },
  canViewSla: Boolean,
  loading: Boolean,
});
const emit = defineEmits(['open', 'sla']);
const { t, locale } = useI18n();
const activity = computed(() => recentTicketActivity(props.tickets));
const members = computed(() =>
  (props.data?.capacity || []).map(row => ({
    ...row,
    measured: capacityPresentation(row),
  }))
);
const teamQuery = ref('');
const teamStatus = ref('');
const teamStatuses = computed(() => [
  ...new Set(members.value.map(member => member.availability)),
]);
const normalizedName = value =>
  value
    .normalize('NFD')
    .replace(/\p{Diacritic}/gu, '')
    .toLowerCase();
const filteredMembers = computed(() => {
  const query = normalizedName(teamQuery.value.trim());
  return members.value.filter(
    member =>
      (!teamStatus.value || member.availability === teamStatus.value) &&
      normalizedName(member.name).includes(query)
  );
});
</script>

<template>
  <details
    v-if="kind === 'team'"
    class="group min-w-0 overflow-hidden rounded-2xl border border-n-weak bg-n-solid-1"
  >
    <summary
      class="flex cursor-pointer list-none items-center gap-2 bg-n-blue-2 px-4 py-3 text-sm font-semibold text-n-slate-12 focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-n-blue-9 [&::-webkit-details-marker]:hidden"
    >
      <span
        class="i-lucide-users size-4 shrink-0 text-n-blue-11"
        aria-hidden="true"
      />
      {{ t('JRC_SERVICE_DESK.REFINEMENT.overview.team') }}
      <span
        class="i-lucide-chevron-down ms-auto size-4 shrink-0 group-open:rotate-180"
        aria-hidden="true"
      />
    </summary>
    <div class="p-3">
      <div v-if="members.length" class="mb-3 grid gap-2">
        <label class="grid gap-1 text-xs">
          {{ t('JRC_SERVICE_DESK.REFINEMENT.overview.search_team') }}
          <input
            v-model="teamQuery"
            type="search"
            class="min-w-0 rounded-lg border border-n-weak bg-n-solid-1 px-2 py-1.5"
          />
        </label>
        <label class="grid gap-1 text-xs">
          {{ t('JRC_SERVICE_DESK.REFINEMENT.overview.team_status') }}
          <select
            v-model="teamStatus"
            class="min-w-0 rounded-lg border border-n-weak bg-n-solid-1 px-2 py-1.5"
          >
            <option value="">{{ t('JRC_SERVICE_DESK.COMMON.all') }}</option>
            <option
              v-for="status in teamStatuses"
              :key="status"
              :value="status"
            >
              {{ t(`JRC_SERVICE_DESK.V2.availability.${status}`) }}
            </option>
          </select>
        </label>
      </div>
      <article
        v-for="member in filteredMembers"
        :key="`${member.unit_id}:${member.id}`"
        class="mb-3 grid gap-2 rounded-lg bg-n-solid-2 p-3 text-xs"
      >
        <div class="flex flex-wrap justify-between gap-2">
          <strong>{{ member.name }}</strong
          ><span>{{
            t(`JRC_SERVICE_DESK.V2.availability.${member.availability}`)
          }}</span>
        </div>
        <template v-if="member.measured">
          <progress
            :value="member.measured.progress"
            :max="member.measured.maximum"
            class="w-full"
            :aria-label="member.name"
          />
          <span>{{
            t('JRC_SERVICE_DESK.REFINEMENT.overview.capacity', {
              active: member.active_tickets,
              total: member.capacity,
            })
          }}</span>
        </template>
        <span v-else>{{
          t('JRC_SERVICE_DESK.REFINEMENT.overview.no_capacity')
        }}</span>
      </article>
      <p v-if="!filteredMembers.length" class="text-xs text-n-slate-11">
        {{
          t(
            members.length
              ? 'JRC_SERVICE_DESK.COMMON.no_records'
              : 'JRC_SERVICE_DESK.REFINEMENT.overview.unmeasured'
          )
        }}
      </p>
    </div>
  </details>
  <Panel
    v-else
    :title="t(`JRC_SERVICE_DESK.REFINEMENT.overview.${kind}`)"
    :icon="
      {
        activity: 'i-lucide-activity',
        risk: 'i-lucide-alarm-clock',
      }[kind]
    "
  >
    <template v-if="kind === 'risk'">
      <p v-if="data?.sla_coverage" class="mb-3 text-xs text-n-slate-11">
        {{ t('JRC_SERVICE_DESK.SIMPLE_SLA.coverage', data.sla_coverage) }}
      </p>
      <template v-if="data?.sla">
        <p class="text-2xl font-semibold text-n-ruby-11">
          {{ data.sla.running_breached }}
        </p>
        <p class="mt-2 text-xs text-n-slate-11">
          {{ t('JRC_SERVICE_DESK.REFINEMENT.overview.breached_clocks') }}
        </p>
        <p class="mt-2 text-xs text-n-slate-11">
          {{
            t('JRC_SERVICE_DESK.REFINEMENT.overview.observed_cycles', {
              count: data.sla.observed_cycles,
            })
          }}
        </p>
        <p class="mt-2 text-xs text-n-slate-11">
          {{ t('JRC_SERVICE_DESK.REFINEMENT.overview.risk_limits') }}
        </p>
      </template>
      <p v-else class="text-xs text-n-slate-11">
        {{ t('JRC_SERVICE_DESK.REFINEMENT.overview.unmeasured') }}
      </p>
      <Button
        v-if="canViewSla"
        class="mt-3"
        size="xs"
        variant="outline"
        :label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.view_sla')"
        @click="emit('sla')"
      />
    </template>
    <template v-else-if="kind === 'activity'">
      <p class="mb-3 text-xs text-n-slate-11">
        {{ t('JRC_SERVICE_DESK.REFINEMENT.overview.activity_notice') }}
      </p>
      <button
        v-for="row in activity"
        :key="row.id"
        type="button"
        class="mb-3 grid w-full gap-1 border-b border-n-weak pb-3 text-start text-xs focus-visible:ring-2 focus-visible:ring-n-blue-9"
        @click="emit('open', row.id)"
      >
        <strong class="break-words text-n-blue-11"
          >{{ row.number || row.id }} - {{ row.title }}</strong
        >
        <span>{{
          row.status?.name || t('JRC_SERVICE_DESK.COMMON.not_available')
        }}</span>
        <time :datetime="row.updated_at" class="text-n-slate-11">{{
          formatTimestamp(row.updated_at, locale)
        }}</time>
      </button>
      <p v-if="!activity.length" class="text-xs text-n-slate-11">
        {{
          t(
            loading
              ? 'JRC_SERVICE_DESK.STATES.loading'
              : 'JRC_SERVICE_DESK.COMMON.no_records'
          )
        }}
      </p>
    </template>
  </Panel>
</template>
