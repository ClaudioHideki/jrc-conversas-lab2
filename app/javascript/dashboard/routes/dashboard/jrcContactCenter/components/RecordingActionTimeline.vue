<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API, {
  timelineSources,
  validTimelinePage,
} from '../helpers/recordingActionTimelineApi';
import { destinationHistoryRoute } from '../../inbox/endingDestinationHistoryContract';
import { projectTaskStatuses } from '../../jrcProjects/taskBoard';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  recordingId: { type: [String, Number], required: true },
  callSessionId: { type: [String, Number], required: true },
  callId: { type: String, required: true },
  authorityKey: { type: String, required: true },
  revision: { type: Number, default: 0 },
});
const { t } = useI18n();
const labels = computed(() => ({
  TITLE: t('RECORDING_ACTION_TIMELINE.TITLE'),
  SCOPE: t('RECORDING_ACTION_TIMELINE.SCOPE'),
  PARTIAL: t('RECORDING_ACTION_TIMELINE.PARTIAL'),
  CURRENT: t('RECORDING_ACTION_TIMELINE.CURRENT'),
  REFRESH: t('RECORDING_ACTION_TIMELINE.REFRESH'),
  RETRY: t('RECORDING_ACTION_TIMELINE.RETRY'),
  LOADING: t('RECORDING_ACTION_TIMELINE.LOADING'),
  DENIED: t('RECORDING_ACTION_TIMELINE.DENIED'),
  ERROR: t('RECORDING_ACTION_TIMELINE.ERROR'),
  EMPTY: t('RECORDING_ACTION_TIMELINE.EMPTY'),
  LATEST: t('RECORDING_ACTION_TIMELINE.LATEST'),
  PREVIOUS: t('RECORDING_ACTION_TIMELINE.PREVIOUS'),
  NEXT: t('RECORDING_ACTION_TIMELINE.NEXT'),
  ACTOR: t('RECORDING_ACTION_TIMELINE.ACTOR'),
  UNKNOWN_ACTOR: t('RECORDING_ACTION_TIMELINE.UNKNOWN_ACTOR'),
  SYSTEM: t('RECORDING_ACTION_TIMELINE.SYSTEM'),
  CORRELATION: t('RECORDING_ACTION_TIMELINE.CORRELATION'),
  NO_CORRELATION: t('RECORDING_ACTION_TIMELINE.NO_CORRELATION'),
  NO_DATE: t('RECORDING_ACTION_TIMELINE.NO_DATE'),
  SOURCE: t('RECORDING_ACTION_TIMELINE.SOURCE'),
  NATIVE_EVENT: t('RECORDING_ACTION_TIMELINE.NATIVE_EVENT'),
  STATUS: t('RECORDING_ACTION_TIMELINE.STATUS'),
  OWNER: t('RECORDING_ACTION_TIMELINE.OWNER'),
  NO_OWNER: t('RECORDING_ACTION_TIMELINE.NO_OWNER'),
  DUE: t('RECORDING_ACTION_TIMELINE.DUE'),
  NO_DUE: t('RECORDING_ACTION_TIMELINE.NO_DUE'),
  OPEN: t('RECORDING_ACTION_TIMELINE.OPEN'),
  OUTCOME: t('RECORDING_ACTION_TIMELINE.OUTCOME'),
  DETAILS: t('RECORDING_ACTION_TIMELINE.DETAILS'),
  NO_STATUS: t('RECORDING_ACTION_TIMELINE.NO_STATUS'),
  'SOURCE_LABELS.analysis': t(
    'RECORDING_ACTION_TIMELINE.SOURCE_LABELS.analysis'
  ),
  'SOURCE_LABELS.reviews': t('RECORDING_ACTION_TIMELINE.SOURCE_LABELS.reviews'),
  'SOURCE_LABELS.tasks': t('RECORDING_ACTION_TIMELINE.SOURCE_LABELS.tasks'),
  'SOURCE_LABELS.tickets': t('RECORDING_ACTION_TIMELINE.SOURCE_LABELS.tickets'),
  'SOURCE_LABELS.relationship': t(
    'RECORDING_ACTION_TIMELINE.SOURCE_LABELS.relationship'
  ),
  'SOURCE_LABELS.automations': t(
    'RECORDING_ACTION_TIMELINE.SOURCE_LABELS.automations'
  ),
  'SOURCE_LABELS.notifications': t(
    'RECORDING_ACTION_TIMELINE.SOURCE_LABELS.notifications'
  ),
  'EVENTS.analysis': t('RECORDING_ACTION_TIMELINE.EVENTS.analysis'),
  'EVENTS.review': t('RECORDING_ACTION_TIMELINE.EVENTS.review'),
  'EVENTS.task_created': t('RECORDING_ACTION_TIMELINE.EVENTS.task_created'),
  'EVENTS.task_updated': t('RECORDING_ACTION_TIMELINE.EVENTS.task_updated'),
  'EVENTS.task_moved': t('RECORDING_ACTION_TIMELINE.EVENTS.task_moved'),
  'EVENTS.task_completed': t('RECORDING_ACTION_TIMELINE.EVENTS.task_completed'),
  'EVENTS.task_reassigned': t(
    'RECORDING_ACTION_TIMELINE.EVENTS.task_reassigned'
  ),
  'EVENTS.task_event': t('RECORDING_ACTION_TIMELINE.EVENTS.task_event'),
  'EVENTS.ticket_event': t('RECORDING_ACTION_TIMELINE.EVENTS.ticket_event'),
  'EVENTS.relationship_event': t(
    'RECORDING_ACTION_TIMELINE.EVENTS.relationship_event'
  ),
  'EVENTS.automation_attempt': t(
    'RECORDING_ACTION_TIMELINE.EVENTS.automation_attempt'
  ),
  'EVENTS.notification_delivery': t(
    'RECORDING_ACTION_TIMELINE.EVENTS.notification_delivery'
  ),
}));
const label = (key, values) =>
  key === 'PAGE'
    ? t('RECORDING_ACTION_TIMELINE.PAGE', values)
    : labels.value[key];
const statuses = computed(() => ({
  open: t('RECORDING_ACTION_TIMELINE.STATUSES.open'),
  in_progress: t('RECORDING_ACTION_TIMELINE.STATUSES.in_progress'),
  completed: t('RECORDING_ACTION_TIMELINE.STATUSES.completed'),
  dismissed: t('RECORDING_ACTION_TIMELINE.STATUSES.dismissed'),
  waiting_customer: t('RECORDING_ACTION_TIMELINE.STATUSES.waiting_customer'),
  waiting_finance: t('RECORDING_ACTION_TIMELINE.STATUSES.waiting_finance'),
  scheduled: t('RECORDING_ACTION_TIMELINE.STATUSES.scheduled'),
  cancelled: t('RECORDING_ACTION_TIMELINE.STATUSES.cancelled'),
  new: t('RECORDING_ACTION_TIMELINE.STATUSES.new'),
  in_contact: t('RECORDING_ACTION_TIMELINE.STATUSES.in_contact'),
  qualified: t('RECORDING_ACTION_TIMELINE.STATUSES.qualified'),
  unqualified: t('RECORDING_ACTION_TIMELINE.STATUSES.unqualified'),
  converted: t('RECORDING_ACTION_TIMELINE.STATUSES.converted'),
  lost: t('RECORDING_ACTION_TIMELINE.STATUSES.lost'),
}));
const outcomes = computed(() => ({
  pending: t('RECORDING_ACTION_TIMELINE.OUTCOMES.pending'),
  succeeded: t('RECORDING_ACTION_TIMELINE.OUTCOMES.succeeded'),
  failed: t('RECORDING_ACTION_TIMELINE.OUTCOMES.failed'),
  blocked: t('RECORDING_ACTION_TIMELINE.OUTCOMES.blocked'),
}));
const currentStatus = event => {
  const value = event.current.status;
  // Ticket names are account-defined, not an enum to reinterpret locally.
  if (event.target?.kind === 'service_desk_ticket')
    return value || label('NO_STATUS');
  const names =
    event.target?.kind === 'project_task'
      ? projectTaskStatuses
      : statuses.value;
  return names[value] || value || label('NO_STATUS');
};
const emptySource = () => ({
  items: [],
  meta: null,
  loading: false,
  error: '',
  timezone: 'UTC',
});
const sources = ref({});
let generation = 0;
let disposed = false;
const controllers = new Map();
const identity = () =>
  JSON.stringify([
    props.accountId,
    props.recordingId,
    props.callSessionId,
    props.callId,
    props.authorityKey,
  ]);
const reset = () => {
  generation += 1;
  controllers.forEach(controller => controller.abort());
  controllers.clear();
  sources.value = Object.fromEntries(
    timelineSources.map(source => [source, emptySource()])
  );
};
reset();
const load = async (source, page = 1) => {
  if (disposed || sources.value[source].loading) return;
  const current = generation;
  const scope = identity();
  const controller = new AbortController();
  controllers.set(source, controller);
  sources.value[source] = { ...emptySource(), loading: true };
  const active = () =>
    !disposed && current === generation && scope === identity();
  try {
    const { data } = await API.page(
      props.accountId,
      props.recordingId,
      source,
      page,
      { signal: controller.signal }
    );
    if (!active()) return;
    if (!validTimelinePage(data, props, source, page))
      throw new TypeError('Invalid native timeline page');
    sources.value[source] = { ...emptySource(), ...data };
  } catch (failure) {
    if (active()) {
      sources.value[source].error = [401, 403, 404].includes(
        failure.response?.status
      )
        ? 'DENIED'
        : 'ERROR';
    }
  } finally {
    if (active()) {
      sources.value[source].loading = false;
      controllers.delete(source);
    }
  }
};
const refresh = () => {
  reset();
  timelineSources.forEach(source => load(source));
};
const loading = computed(() =>
  timelineSources.some(source => sources.value[source].loading)
);
const queried = computed(() =>
  timelineSources.some(source => sources.value[source].meta)
);
const events = computed(() =>
  timelineSources
    .flatMap(source =>
      sources.value[source].items.map(item => ({
        ...item,
        source,
        timezone: sources.value[source].timezone,
      }))
    )
    .sort((left, right) => {
      const a = left.occurred_at ? Date.parse(left.occurred_at) : -Infinity;
      const b = right.occurred_at ? Date.parse(right.occurred_at) : -Infinity;
      return b - a || left.id.localeCompare(right.id);
    })
);
const timestamp = (value, timezone) =>
  value
    ? new Intl.DateTimeFormat('pt-BR', {
        timeZone: timezone,
        dateStyle: 'short',
        timeStyle: 'short',
      }).format(new Date(value))
    : label('NO_DATE');
const due = event => {
  if (event.current.due_at)
    return timestamp(event.current.due_at, event.timezone);
  if (event.current.due_on)
    return event.current.due_on.split('-').reverse().join('/');
  return label('NO_DUE');
};
const author = event =>
  event.actor.name ||
  event.actor.id ||
  label(event.actor.kind === 'service' ? 'SYSTEM' : 'UNKNOWN_ACTOR');
const targetRoute = target => {
  if (target?.kind === 'relationship_action')
    return {
      name: 'jrc_relationship_actions',
      params: { accountId: props.accountId },
      query: { action_id: target.id },
    };
  return destinationHistoryRoute(target, props.accountId);
};
watch(identity, reset, { flush: 'sync' });
watch(() => props.revision, refresh);
onMounted(refresh);
onBeforeUnmount(() => {
  disposed = true;
  reset();
});
</script>

<template>
  <section
    class="min-w-0 space-y-3 rounded-lg border border-n-blue-6 p-3 text-sm"
    data-recording-action-timeline
  >
    <div class="flex flex-wrap items-center justify-between gap-2">
      <h3 class="font-semibold">{{ label('TITLE') }}</h3>
      <button
        type="button"
        class="rounded-lg border border-n-weak px-3 py-2 text-sm disabled:opacity-50"
        data-timeline-refresh
        :disabled="loading"
        @click="refresh"
      >
        {{ label('REFRESH') }}
      </button>
    </div>
    <p class="break-words text-xs text-n-slate-11">{{ label('SCOPE') }}</p>
    <p class="break-words text-xs text-n-slate-11" data-timeline-coverage>
      {{ label('PARTIAL') }}
    </p>
    <div class="grid min-w-0 gap-2 sm:grid-cols-2">
      <section
        v-for="source in timelineSources"
        :key="source"
        class="min-w-0 space-y-2 rounded-lg border border-n-weak p-2"
        :data-timeline-source="source"
        :aria-busy="sources[source].loading"
      >
        <h4 class="break-words font-medium">
          {{ label(`SOURCE_LABELS.${source}`) }}
        </h4>
        <p v-if="sources[source].loading" role="status" class="text-xs">
          {{ label('LOADING') }}
        </p>
        <p
          v-else-if="sources[source].error"
          role="alert"
          class="break-words text-xs text-n-ruby-11"
        >
          {{ label(sources[source].error) }}
        </p>
        <template v-else-if="sources[source].meta">
          <p class="text-xs" data-timeline-source-page>
            {{
              label('PAGE', {
                ...sources[source].meta,
                pages: Math.max(1, sources[source].meta.pages),
              })
            }}
          </p>
          <p v-if="source === 'analysis'" class="text-xs text-n-slate-11">
            {{ label('LATEST') }}
          </p>
        </template>
        <div class="flex flex-wrap gap-2">
          <template v-if="sources[source].meta?.pages > 1">
            <button
              type="button"
              class="rounded border border-n-weak px-2 py-1 text-xs disabled:opacity-50"
              data-timeline-previous
              :disabled="sources[source].meta.page <= 1"
              @click="load(source, sources[source].meta.page - 1)"
            >
              {{ label('PREVIOUS') }}
            </button>
            <button
              type="button"
              class="rounded border border-n-weak px-2 py-1 text-xs disabled:opacity-50"
              data-timeline-next
              :disabled="
                sources[source].meta.page >= sources[source].meta.pages
              "
              @click="load(source, sources[source].meta.page + 1)"
            >
              {{ label('NEXT') }}
            </button>
          </template>
          <button
            v-if="sources[source].error"
            type="button"
            class="rounded border border-n-weak px-2 py-1 text-xs"
            data-timeline-retry
            @click="load(source)"
          >
            {{ label('RETRY') }}
          </button>
        </div>
      </section>
    </div>
    <p v-if="queried && !loading && !events.length" data-timeline-empty>
      {{ label('EMPTY') }}
    </p>
    <ol class="space-y-3" data-timeline-events>
      <li
        v-for="event in events"
        :key="`${event.source}:${event.id}`"
        class="min-w-0 space-y-2 rounded-lg border border-n-weak p-3"
        :data-timeline-event="event.id"
      >
        <h4 class="break-words font-semibold">
          {{ label(`EVENTS.${event.event_type}`) }}
        </h4>
        <time v-if="event.occurred_at" :datetime="event.occurred_at">
          {{ timestamp(event.occurred_at, event.timezone) }}
        </time>
        <p v-else>{{ label('NO_DATE') }}</p>
        <dl class="grid min-w-0 gap-2 text-xs sm:grid-cols-2">
          <div class="min-w-0">
            <dt class="text-n-slate-11">{{ label('SOURCE') }}</dt>
            <dd class="break-words">
              {{ label(`SOURCE_LABELS.${event.source}`) }}
            </dd>
          </div>
          <div class="min-w-0">
            <dt class="text-n-slate-11">{{ label('ACTOR') }}</dt>
            <dd class="break-words">{{ author(event) }}</dd>
          </div>
          <div v-if="event.outcome" class="min-w-0 sm:col-span-2">
            <dt class="text-n-slate-11">{{ label('OUTCOME') }}</dt>
            <dd class="break-words">
              {{ outcomes[event.outcome] || event.outcome }}
              <time
                v-if="event.finished_at"
                :datetime="event.finished_at"
                class="block"
              >
                {{ timestamp(event.finished_at, event.timezone) }}
              </time>
            </dd>
          </div>
          <div
            v-if="event.event_type === 'notification_delivery'"
            class="min-w-0 sm:col-span-2"
          >
            <dt class="text-n-slate-11">{{ label('OUTCOME') }}</dt>
            <dd class="break-words" data-timeline-notification-event>
              {{
                t(
                  `JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.${event.notification_state.toUpperCase()}`
                )
              }}
            </dd>
          </div>
        </dl>
        <section
          v-if="event.notification"
          class="min-w-0 space-y-2 rounded border border-n-weak p-2 text-xs"
          data-timeline-notification
        >
          <h5 class="break-words font-medium">
            {{ t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.TITLE') }}
          </h5>
          <p class="break-words" data-timeline-notification-state>
            {{
              t(
                `JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.${event.notification.state.toUpperCase()}`
              )
            }}
          </p>
          <time
            v-if="
              event.notification.delivered_at ||
              event.notification.last_attempted_at
            "
            :datetime="
              event.notification.delivered_at ||
              event.notification.last_attempted_at
            "
            data-timeline-notification-time
          >
            {{
              timestamp(
                event.notification.delivered_at ||
                  event.notification.last_attempted_at,
                event.timezone
              )
            }}
          </time>
        </section>
        <section
          v-if="event.current"
          class="min-w-0 space-y-2 rounded border border-n-weak p-2 text-xs"
          data-timeline-current
        >
          <h5 class="break-words font-medium">{{ label('CURRENT') }}</h5>
          <p class="break-words">{{ event.current.title }}</p>
          <dl class="grid min-w-0 gap-2 sm:grid-cols-3">
            <div class="min-w-0">
              <dt class="text-n-slate-11">{{ label('STATUS') }}</dt>
              <dd class="break-words" data-timeline-current-status>
                {{ currentStatus(event) }}
              </dd>
            </div>
            <div class="min-w-0">
              <dt class="text-n-slate-11">{{ label('OWNER') }}</dt>
              <dd class="break-words">
                {{ event.current.assignee?.name || label('NO_OWNER') }}
              </dd>
            </div>
            <div class="min-w-0">
              <dt class="text-n-slate-11">{{ label('DUE') }}</dt>
              <dd>{{ due(event) }}</dd>
            </div>
          </dl>
        </section>
        <details class="text-xs" data-timeline-details>
          <summary class="cursor-pointer text-n-slate-11">
            {{ label('DETAILS') }}
          </summary>
          <dl class="mt-2 grid min-w-0 gap-2 sm:grid-cols-2">
            <div class="min-w-0">
              <dt class="text-n-slate-11">{{ label('CORRELATION') }}</dt>
              <dd class="break-all">
                {{ event.correlation_id || label('NO_CORRELATION') }}
              </dd>
            </div>
            <div class="min-w-0">
              <dt class="text-n-slate-11">{{ label('NATIVE_EVENT') }}</dt>
              <dd class="break-all">{{ event.native_event }}</dd>
            </div>
            <div v-if="event.result_code" class="min-w-0 sm:col-span-2">
              <dt class="text-n-slate-11">{{ label('OUTCOME') }}</dt>
              <dd class="break-all">{{ event.result_code }}</dd>
            </div>
          </dl>
        </details>
        <RouterLink
          v-if="event.target && targetRoute(event.target)"
          :to="targetRoute(event.target)"
          class="inline-block rounded border border-n-weak px-3 py-2 text-xs"
          data-timeline-open
        >
          {{ label('OPEN') }}
        </RouterLink>
      </li>
    </ol>
  </section>
</template>
