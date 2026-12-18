<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute } from 'vue-router';
import { useMapGetter } from 'dashboard/composables/store';
import API from 'dashboard/api/jrcContactCenter';
import TeamQueuesAPI from 'dashboard/api/jrcContactCenterTeamQueues';
import CalendarDetailsFields from './CalendarDetailsFields.vue';
import { validCalendarDefinition } from '../helpers/calendarForm';
import { teamRosterReviewAuthority } from '../composables/useTeamRosterWithdrawalReview';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  teamId: { type: [String, Number], required: true },
  mode: {
    type: String,
    required: true,
    validator: value => ['hours', 'distribution'].includes(value),
  },
});
const emit = defineEmits(['denied']);
const { t } = useI18n();
const route = useRoute();
const currentUser = useMapGetter('getCurrentUser');
const authority = computed(() =>
  teamRosterReviewAuthority(currentUser.value, props.accountId)
);
const queues = ref([]);
const selected = ref('');
const loading = ref(false);
const readingCalendar = ref(false);
const failed = ref(false);
const calendarFailed = ref(false);
const calendar = ref(null);
let generation = 0;
let calendarGeneration = 0;
const queue = computed(() =>
  queues.value.find(row => row.id === selected.value)
);
const strategy = computed(
  () =>
    ({
      provider: t('JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.PROVIDER'),
      round_robin: t('JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.ROUND_ROBIN'),
    })[queue.value?.strategy] || queue.value?.strategy
);
const status = computed(
  () =>
    ({
      active: t('JRC_CONTACT_CENTER.ADMIN.ACTIVE'),
      inactive: t('JRC_CONTACT_CENTER.ADMIN.INACTIVE'),
    })[queue.value?.status] || queue.value?.status
);
const definition = computed(
  () => calendar.value?.binding?.calendar_snapshot?.definition
);
const destination = computed(() => ({
  name: 'jrc_contact_center_admin_section',
  params: {
    accountId: props.accountId,
    section: props.mode === 'hours' ? 'hours' : 'queues',
  },
  query:
    props.mode === 'hours'
      ? {
          ...route.query,
          calendar_unit: queue.value?.unit_id,
          calendar_page: 1,
        }
      : {
          ...route.query,
          queues_tab: 'queues',
          queues_q: queue.value?.name,
          queues_status: undefined,
          queues_page: 1,
        },
}));
const deny = () => {
  generation += 1;
  calendarGeneration += 1;
  queues.value = [];
  selected.value = '';
  calendar.value = null;
  loading.value = false;
  readingCalendar.value = false;
  emit('denied');
};
const load = async () => {
  generation += 1;
  const current = generation;
  queues.value = [];
  selected.value = '';
  loading.value = true;
  failed.value = false;
  try {
    const { data } = await TeamQueuesAPI.show(props.accountId, props.teamId);
    if (current !== generation) return;
    queues.value = data.item.queues;
    selected.value = queues.value[0]?.id || '';
  } catch (error) {
    if (current !== generation) return;
    if ([401, 403, 404].includes(error.response?.status)) deny();
    else failed.value = true;
  } finally {
    if (current === generation) loading.value = false;
  }
};
const loadCalendar = async () => {
  calendarGeneration += 1;
  const current = calendarGeneration;
  calendar.value = null;
  calendarFailed.value = false;
  readingCalendar.value = false;
  if (props.mode !== 'hours' || !queue.value) return;
  const { id, unit_id: unitId } = queue.value;
  const accountId = String(props.accountId);
  readingCalendar.value = true;
  try {
    const { data } = await API.queueCalendar(accountId, unitId, id);
    if (current !== calendarGeneration) return;
    if (
      data.account_id !== accountId ||
      data.unit_id !== unitId ||
      data.queue_id !== id ||
      (data.binding &&
        !validCalendarDefinition(data.binding.calendar_snapshot?.definition))
    )
      throw new Error('Invalid queue calendar scope or definition');
    calendar.value = data;
  } catch (error) {
    if (current !== calendarGeneration) return;
    if ([401, 403, 404].includes(error.response?.status)) deny();
    else calendarFailed.value = true;
  } finally {
    if (current === calendarGeneration) readingCalendar.value = false;
  }
};
watch(() => [props.accountId, props.teamId, authority.value], load, {
  immediate: true,
  flush: 'sync',
});
watch(() => [selected.value, props.mode], loadCalendar, { flush: 'sync' });
onBeforeUnmount(() => {
  generation += 1;
  calendarGeneration += 1;
});
</script>

<template>
  <div class="min-w-0 space-y-3 text-n-slate-12" :data-team-policy="mode">
    <p class="text-sm text-n-slate-11">
      {{ t('JRC_CONTACT_CENTER_TEAMS.POLICIES_HELP') }}
    </p>
    <p class="text-sm text-n-amber-11">
      {{ t('JRC_CONTACT_CENTER.ADMIN.LOCAL_PROVIDER_PENDING') }}
    </p>
    <p v-if="loading" role="status">
      {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
    </p>
    <p v-else-if="failed" role="alert">
      {{ t('JRC_CONTACT_CENTER_TEAMS.LOAD_ERROR') }}
    </p>
    <p v-else-if="!queues.length" class="text-sm">
      {{ t('JRC_CONTACT_CENTER_TEAMS.EMPTY') }}
    </p>
    <template v-else>
      <label class="grid min-w-0 gap-1 text-sm">
        <span>{{ t('JRC_CONTACT_CENTER_TEAMS.SELECT_QUEUE') }}</span>
        <select
          v-model="selected"
          data-team-policy-queue
          class="w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
        >
          <option v-for="row in queues" :key="row.id" :value="row.id">
            {{ row.name }}
          </option>
        </select>
      </label>
      <p v-if="queue" class="break-words text-sm text-n-slate-11">
        {{ queue.unit_name }}
      </p>
      <template v-if="mode === 'hours'">
        <p v-if="readingCalendar" role="status">
          {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
        </p>
        <p v-else-if="calendarFailed" role="alert">
          {{ t('JRC_CONTACT_CENTER_TEAMS.LOAD_ERROR') }}
        </p>
        <template v-else-if="calendar">
          <template v-if="definition">
            <p class="text-sm font-semibold">
              {{ t('JRC_CONTACT_CENTER_TEAMS.HOURS_SNAPSHOT') }}
            </p>
            <p
              v-if="calendar.calendar_changed"
              class="text-sm text-n-amber-11"
              data-team-calendar-changed
            >
              {{ t('JRC_CONTACT_CENTER_TEAMS.CALENDAR_CHANGED') }}
            </p>
            <CalendarDetailsFields :model-value="definition" disabled />
          </template>
          <p v-else class="text-sm" data-team-no-calendar>
            {{ t('JRC_CONTACT_CENTER_TEAMS.NO_CALENDAR') }}
          </p>
        </template>
      </template>
      <dl v-else-if="queue" class="grid gap-1 text-sm">
        <dt class="font-semibold">
          {{ t('JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.STRATEGY') }}
        </dt>
        <dd data-team-queue-strategy>{{ strategy }}</dd>
        <dt class="font-semibold">
          {{ t('JRC_CONTACT_CENTER.ADMIN.STATUS') }}
        </dt>
        <dd>{{ status }}</dd>
      </dl>
      <RouterLink
        :to="destination"
        class="inline-flex rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
        data-team-policy-manage
      >
        {{
          mode === 'hours'
            ? t('JRC_CONTACT_CENTER_TEAMS.MANAGE_HOURS')
            : t('JRC_CONTACT_CENTER_TEAMS.MANAGE_DISTRIBUTION')
        }}
      </RouterLink>
    </template>
    <button
      type="button"
      :disabled="loading || readingCalendar"
      class="rounded-lg px-3 py-2 text-sm text-n-blue-11 disabled:opacity-40"
      data-team-policy-reload
      @click="load"
    >
      {{ t('JRC_CONTACT_CENTER_TEAMS.RELOAD') }}
    </button>
  </div>
</template>
