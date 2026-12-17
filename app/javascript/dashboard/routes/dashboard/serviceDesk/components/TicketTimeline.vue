<script setup>
import { computed, onBeforeUnmount, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import API from 'dashboard/api/serviceDeskCockpit';
import HistoryEventCard from './HistoryEventCard.vue';
import State from './ServiceDeskState.vue';
import NotificationControls from './NotificationControls.vue';
import ServiceDeskDialog from './ServiceDeskDialog.vue';
import LookupSelect from './LookupSelect.vue';
import { useServiceDesk } from '../composables/useServiceDesk';
import { useTicketTimeline } from '../composables/useTicketTimeline';
import { communicationLabels } from '../helpers/communicationLabels';
import { v2Labels } from '../helpers/v2Labels';
import { formatTimestamp } from '../helpers/presentation';
import {
  conversationGroups,
  filterConversations,
} from '../helpers/conversationPresentation';
import {
  visibleTimelineItems,
  outgoingInteraction,
} from '../helpers/detailExperience';
import { newRequestKey } from '../helpers/drafts';

const props = defineProps({
  ticket: { type: Object, required: true },
  revision: { type: Number, default: 0 },
  onlyFiles: Boolean,
  compact: Boolean,
  hideAttachments: Boolean,
  statusOnly: Boolean,
  selectionLocked: Boolean,
  attendance: Boolean,
  conversations: { type: Array, default: () => [] },
  view: { type: String, default: 'all' },
});
const emit = defineEmits(['republish', 'updated']);
const { t, tm, rt, locale } = useI18n();
const labels = computed(() => communicationLabels(t));
const values = computed(() => v2Labels(t));
const eventLabels = computed(() => tm('JRC_SERVICE_DESK.OPS.EVENTS'));
const session = useServiceDesk();
const filters = reactive({
  event_type: '',
  author_id: '',
  date_from: '',
  date_to: '',
});
const appliedFilters = ref({});
const effectiveView = computed(() => (props.onlyFiles ? 'files' : props.view));
const attendanceFilter = ref('attendance');
const timelineView = computed(() =>
  props.attendance ? attendanceFilter.value : effectiveView.value
);
const { items, cursor, status, busy, load } = useTicketTimeline({
  get ticket() {
    return props.ticket;
  },
  get revision() {
    return props.revision;
  },
  get view() {
    return timelineView.value;
  },
  get filters() {
    return appliedFilters.value;
  },
});
const feedback = ref(null);
const action = ref(null);
const actionBody = ref('');
const actionReason = ref('');
const actionBusy = ref(false);
const actionError = ref('');
let actionKey;
const preview = ref(null);
let alive = true;
let requestEpoch = 0;
let requestController = new AbortController();
const currentRequest = (context, ticket, turn) =>
  alive &&
  turn === requestEpoch &&
  context === session.state.context &&
  session.state.status === 'ready' &&
  ticket.account_id === props.ticket.account_id &&
  ticket.id === props.ticket.id;
const visibleItems = computed(() => {
  const rows = visibleTimelineItems(items.value, timelineView.value);
  return props.statusOnly
    ? rows.filter(row =>
        ['ticket_created', 'status_changed', 'lifecycle_transitioned'].includes(
          row.event_type
        )
      )
    : rows;
});
const conversationFilter = ref('all');
const conversationSearch = ref('');
const selectedConversation = ref('');
const isConversation = computed(() => effectiveView.value === 'conversations');
const isThread = computed(() => effectiveView.value === 'thread');
const dayFormatter = computed(
  () =>
    new Intl.DateTimeFormat(locale.value.replace('_', '-'), {
      dateStyle: 'long',
    })
);
const threadDay = value => {
  const date = new Date(value);
  return value && Number.isFinite(date.getTime())
    ? dayFormatter.value.format(date)
    : '';
};
const threadHistory = ref(null);
const groups = computed(() =>
  conversationGroups(visibleItems.value, props.conversations)
);
const conversationChannels = computed(() => [
  ...new Set(groups.value.map(group => group.channel)),
]);
const shownGroups = computed(() =>
  filterConversations(
    groups.value,
    conversationFilter.value,
    conversationSearch.value
  )
);
const activeConversation = computed(
  () =>
    shownGroups.value.find(group => group.key === selectedConversation.value) ||
    shownGroups.value[0] ||
    null
);
const activeConversationRoute = computed(() => {
  const { context, status: sessionStatus } = session.state;
  if (
    sessionStatus !== 'ready' ||
    !props.ticket.permissions?.view_conversations ||
    String(context?.account_id) !== String(props.ticket.account_id)
  )
    return null;

  const link = props.conversations.find(
    row =>
      String(row.id) === activeConversation.value?.conversationId &&
      row.channel === activeConversation.value.channel &&
      ['email', 'whatsapp'].includes(row.channel)
  );
  if (!link || !/^[1-9]\d*$/.test(String(link.display_id))) return null;

  return {
    name: 'inbox_conversation',
    params: { accountId: context.account_id, conversation_id: link.display_id },
  };
});
const displayedItems = computed(() => {
  if (isThread.value) return visibleItems.value.slice().reverse();
  return isConversation.value
    ? activeConversation.value?.rows || []
    : visibleItems.value;
});
const privateRow = row =>
  row.private === true ||
  ['internal', 'technical_team'].includes(row.visibility);
const attendanceEventLabel = row => {
  if (
    eventLabels.value[row.event_type] &&
    row.event_type !== 'lifecycle_transitioned'
  )
    return rt(eventLabels.value[row.event_type]);

  return (
    {
      close: labels.value.events.closed,
      resolve: labels.value.events.resolved,
      reopen: labels.value.events.reopened,
      cancel: t('JRC_SERVICE_DESK.ADMIN.phases.cancelled'),
    }[row.data?.action] || labels.value.events.status_changed
  );
};
const attendanceInitials = name =>
  (name || '')
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map(part => part.charAt(0))
    .join('')
    .toLocaleUpperCase();
const threadChannels = computed(
  () => new Map(props.conversations.map(link => [link.id, link.channel]))
);
const rowChannel = row =>
  row.channel ||
  (isThread.value ? threadChannels.value.get(row.conversation_id) : null);
watch(
  () => isThread.value && displayedItems.value.at(-1)?.key,
  key => {
    if (key && threadHistory.value)
      threadHistory.value.scrollTop = threadHistory.value.scrollHeight;
  },
  { flush: 'post' }
);
const channelLabel = key =>
  values.value.channel[key] ||
  t(
    `JRC_SERVICE_DESK.REFINEMENT.conversations.${key === 'portal' ? 'portal' : 'other'}`
  );
const groupTitle = group =>
  group.conversationId
    ? t('JRC_SERVICE_DESK.REFINEMENT.conversations.conversation', {
        id: group.conversationId,
      })
    : t('JRC_SERVICE_DESK.REFINEMENT.conversations.updates');
watch(
  () => props.ticket.id,
  () => {
    conversationFilter.value = 'all';
    conversationSearch.value = '';
    selectedConversation.value = '';
  }
);
const historyTypes = computed(() =>
  Object.entries(eventLabels.value).map(([value, label]) => ({
    value,
    label,
  }))
);
const applyFilters = () => {
  appliedFilters.value = Object.fromEntries(
    Object.entries(filters).filter(([, value]) => value)
  );
};
const openAction = (kind, row, file = null) => {
  action.value = { kind, row, file };
  actionBody.value = row.body || '';
  actionReason.value = '';
  actionError.value = '';
  actionKey = newRequestKey();
};
const actionTitle = computed(() => {
  const label =
    { edit: 'edit_note', file: 'delete_file' }[action.value?.kind] ||
    'delete_note';
  return t(`JRC_SERVICE_DESK.REDESIGN_DETAIL.${label}`);
});
const confirmAction = async () => {
  if (actionBusy.value || !action.value || actionReason.value.trim().length < 3)
    return;
  const context = session.state.context;
  const ticket = props.ticket;
  const current = action.value;
  const turn = requestEpoch;
  const body = actionBody.value;
  actionBusy.value = true;
  actionError.value = '';
  try {
    const reason = actionReason.value.trim();
    let ack;
    if (current.kind === 'edit') {
      ack = await API.updateNote(
        ticket.account_id,
        ticket.id,
        current.row.id,
        body,
        reason,
        actionKey,
        requestController.signal
      );
    } else if (current.kind === 'file') {
      ack = await API.deleteAttachment(
        ticket.account_id,
        ticket.id,
        current.row.id,
        current.file.id,
        reason,
        requestController.signal
      );
    } else {
      ack = await API.deleteNote(
        ticket.account_id,
        ticket.id,
        current.row.id,
        reason,
        requestController.signal
      );
    }
    if (!currentRequest(context, ticket, turn)) return;
    const operation = {
      edit: 'update_note',
      file: 'delete_attachment',
      delete: 'delete_note',
    }[current.kind];
    if (
      ack.applied !== true ||
      ack.operation !== operation ||
      String(ack.account_id) !== ticket.account_id ||
      String(ack.ticket_id) !== ticket.id
    )
      throw new Error('Invalid acknowledgement');
    const rows = await load();
    if (!currentRequest(context, ticket, turn)) return;
    if (!rows) throw new Error('Readback unavailable');
    if (
      current.kind === 'edit' &&
      !rows.some(
        row =>
          row.kind === 'note' &&
          row.id === String(ack.result_id) &&
          row.body === body
      )
    )
      throw new Error('Correction not confirmed');
    action.value = null;
    feedback.value = 'saved';
    emit('updated');
  } catch (error) {
    if (!currentRequest(context, ticket, turn)) return;
    const failure =
      { 409: 'conflict', 401: 'denied', 403: 'denied' }[
        error.response?.status
      ] || 'error';
    actionError.value = t(`JRC_SERVICE_DESK.COCKPIT.${failure}`);
  } finally {
    if (currentRequest(context, ticket, turn)) actionBusy.value = false;
  }
};
const closePreview = () => {
  if (preview.value) URL.revokeObjectURL(preview.value.url);
  preview.value = null;
};
const canPreview = attachment =>
  [
    'image/png',
    'image/jpeg',
    'image/gif',
    'image/webp',
    'image/avif',
    'application/pdf',
  ].includes(attachment.content_type);
const download = async (row, attachment, display = false) => {
  const context = session.state.context;
  const ticket = props.ticket;
  const turn = requestEpoch;
  try {
    const blob = await API.timelineAttachment(
      context.account_id,
      ticket.id,
      row.kind,
      row.id,
      attachment.id,
      requestController.signal
    );
    if (!currentRequest(context, ticket, turn)) return;
    const url = URL.createObjectURL(blob);
    if (display && canPreview(attachment)) {
      closePreview();
      preview.value = {
        url,
        filename: attachment.filename,
        type: attachment.content_type,
      };
    } else {
      const anchor = document.createElement('a');
      anchor.href = url;
      anchor.download = attachment.filename;
      anchor.click();
      URL.revokeObjectURL(url);
    }
  } catch {
    if (currentRequest(context, ticket, turn)) feedback.value = 'unavailable';
  }
};
const fileSize = value =>
  value >= 1024 * 1024
    ? `${(value / (1024 * 1024)).toFixed(1)} MB`
    : `${Math.ceil((value || 0) / 1024)} KB`;
const messageState = row => {
  if (row.kind === 'message') {
    if (row.private || !['outgoing', 'template'].includes(row.message_type))
      return '';

    return (
      values.value.delivery[row.delivery_state] || values.value.delivery.unknown
    );
  }
  if (!row.status) return '';

  return (
    values.value.state[row.status] ||
    values.value.delivery[row.status] ||
    t(
      `JRC_SERVICE_DESK.REDESIGN_DETAIL.message_states.${row.status}`,
      t('JRC_SERVICE_DESK.COMMON.not_available')
    )
  );
};
watch(
  [
    () => props.ticket.id,
    () => props.ticket.account_id,
    () => session.state.context,
    () => session.state.status,
    effectiveView,
  ],
  () => {
    requestEpoch += 1;
    requestController.abort();
    requestController = new AbortController();
    action.value = null;
    actionBusy.value = false;
    feedback.value = null;
    closePreview();
  }
);
onBeforeUnmount(() => {
  alive = false;
  requestEpoch += 1;
  requestController.abort();
  closePreview();
});
</script>

<template>
  <section
    v-if="attendance"
    class="grid gap-5"
  >
    <header class="flex flex-wrap items-center justify-between gap-3">
      <h2 class="text-lg font-semibold text-n-slate-12">
        {{ t('JRC_SERVICE_DESK.FIELDS.attendance') }}
      </h2>
      <div class="relative w-full sm:w-56">
        <span
          class="i-lucide-list-filter pointer-events-none absolute start-3 top-1/2 size-4 -translate-y-1/2 text-n-slate-11"
          aria-hidden="true"
        />
        <select
          v-model="attendanceFilter"
          :aria-label="t('JRC_SERVICE_DESK.FIELDS.attendance')"
          class="w-full rounded-lg border border-n-weak bg-n-solid-1 py-2 ps-9 pe-8 text-sm"
        >
          <option value="attendance">
            {{ t('JRC_SERVICE_DESK.COMMON.all') }}
          </option>
          <option
            v-if="ticket.permissions.view_notes"
            value="attendance_notes"
          >
            {{ labels.kinds.note }}
          </option>
          <option
            v-if="ticket.permissions.view_history"
            value="attendance_flow"
          >
            {{ t('JRC_SERVICE_DESK.R2.event_type') }}
          </option>
        </select>
      </div>
    </header>
    <State
      v-if="!['ready', 'empty'].includes(status)"
      :status="status"
      retry
      @retry="load()"
    />
    <p
      v-else-if="!displayedItems.length"
      class="py-3 text-sm text-n-slate-11"
    >
      {{ labels.empty }}
    </p>
    <ol
      v-else
      class="m-0 list-none p-0"
      role="list"
    >
      <li
        v-for="row in displayedItems"
        :key="row.key"
        class="relative ps-12 pb-6 last:pb-0 before:absolute before:start-4 before:top-8 before:h-[calc(100%-2rem)] before:w-px before:bg-n-weak last:before:hidden"
      >
        <span
          class="absolute start-0 top-0 flex size-8 items-center justify-center rounded-full text-xs font-bold"
          :class="
            ['close', 'resolve'].includes(row.data?.action)
              ? 'bg-n-teal-3 text-n-teal-11'
              : 'bg-n-blue-3 text-n-blue-11'
          "
          aria-hidden="true"
        >
          <span
            v-if="row.kind === 'event'"
            class="size-4"
            :class="
              ['close', 'resolve'].includes(row.data?.action)
                ? 'i-lucide-check'
                : 'i-lucide-circle-dot'
            "
          />
          <template v-else>{{ attendanceInitials(row.author?.name) }}</template>
        </span>
        <article class="grid min-w-0 gap-1 py-1">
          <header class="flex flex-wrap items-center gap-x-2 gap-y-1">
            <h3 class="break-words text-sm font-semibold text-n-slate-12">
              {{
                row.kind === 'event'
                  ? attendanceEventLabel(row)
                  : row.author?.name ||
                    t('JRC_SERVICE_DESK.COMMON.not_informed')
              }}
            </h3>
            <time
              :datetime="row.created_at"
              class="text-xs text-n-slate-11"
            >
              {{ formatTimestamp(row.created_at, locale) }}
            </time>
            <span
              v-if="row.kind === 'note'"
              class="rounded-md bg-n-blue-3 px-1.5 py-0.5 text-xs font-medium text-n-blue-11"
            >
              {{
                privateRow(row)
                  ? t('JRC_SERVICE_DESK.FIELDS.note')
                  : values.visibility[row.visibility] || labels.kinds.note
              }}
            </span>
          </header>
          <p
            v-if="row.kind === 'note' && row.body"
            class="whitespace-pre-wrap break-words text-sm"
          >
            {{ row.body }}
          </p>
          <p
            v-if="row.kind === 'event' && row.data?.closing_reason"
            class="whitespace-pre-wrap break-words text-sm"
          >
            <span class="font-medium text-n-slate-11">
              {{ t('JRC_SERVICE_DESK.SIMPLE_SLA.closing_reason') }}
            </span>
            {{ row.data.closing_reason }}
          </p>
        </article>
      </li>
    </ol>
    <Button
      v-if="cursor"
      class="justify-self-start"
      variant="outline"
      size="sm"
      :disabled="busy"
      :label="labels.more"
      @click="load(true)"
    />
  </section>
  <section
    v-else
    class="grid gap-3"
  >
    <form
      v-if="effectiveView === 'history' && !compact"
      class="grid gap-3 rounded-lg border border-n-weak bg-n-solid-2 p-3 sm:grid-cols-2"
      @submit.prevent="applyFilters"
    >
      <label class="grid gap-1 text-xs">
        {{ t('JRC_SERVICE_DESK.REDESIGN_DETAIL.event_type') }}
        <select
          v-model="filters.event_type"
          class="rounded-lg border border-n-weak bg-n-solid-1 p-2"
        >
          <option value="">{{ t('JRC_SERVICE_DESK.COMMON.all') }}</option>
          <option
            v-for="item in historyTypes"
            :key="item.value"
            :value="item.value"
          >
            {{ item.label }}
          </option>
        </select>
      </label>
      <LookupSelect
        v-model="filters.author_id"
        resource="assignees"
        :unit-id="ticket.unit_id"
        :label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.author')"
      />
      <label class="grid gap-1 text-xs">
        {{ t('JRC_SERVICE_DESK.COMMON.date_from') }}
        <input
          v-model="filters.date_from"
          type="date"
          class="rounded-lg border border-n-weak bg-n-solid-1 p-2"
        />
      </label>
      <label class="grid gap-1 text-xs">
        {{ t('JRC_SERVICE_DESK.COMMON.date_to') }}
        <input
          v-model="filters.date_to"
          type="date"
          :min="filters.date_from"
          class="rounded-lg border border-n-weak bg-n-solid-1 p-2"
        />
      </label>
      <div class="col-span-full flex gap-2">
        <Button
          type="submit"
          size="xs"
          :disabled="
            busy ||
            (!!filters.date_from &&
              !!filters.date_to &&
              filters.date_from > filters.date_to)
          "
          :label="t('JRC_SERVICE_DESK.COMMON.apply')"
        />
        <Button
          type="button"
          size="xs"
          color="slate"
          variant="ghost"
          :disabled="busy"
          :label="t('JRC_SERVICE_DESK.COMMON.clear')"
          @click="
            Object.keys(filters).forEach(key => (filters[key] = ''));
            applyFilters();
          "
        />
      </div>
    </form>
    <div
      :class="
        isConversation
          ? 'grid min-w-0 gap-3 min-[1100px]:grid-cols-[minmax(150px,0.7fr)_minmax(0,2fr)]'
          : ''
      "
    >
      <aside
        v-if="isConversation"
        class="min-w-0 self-start rounded-xl border border-n-weak bg-n-solid-1 p-3"
      >
        <h3 class="mb-2 text-sm font-semibold">
          {{ t('JRC_SERVICE_DESK.REFINEMENT.conversations.title') }}
        </h3>
        <input
          v-model="conversationSearch"
          :disabled="selectionLocked"
          :aria-label="t('JRC_SERVICE_DESK.COMMON.search')"
          :placeholder="t('JRC_SERVICE_DESK.COMMON.search')"
          class="w-full rounded-lg border border-n-weak bg-n-solid-1 p-2 text-xs"
        />
        <div class="my-3 flex flex-wrap gap-1">
          <Button
            size="xs"
            :variant="conversationFilter === 'all' ? 'solid' : 'ghost'"
            :disabled="selectionLocked"
            :label="t('JRC_SERVICE_DESK.COMMON.all')"
            @click="conversationFilter = 'all'"
          />
          <Button
            v-for="channel in conversationChannels"
            :key="channel"
            size="xs"
            :variant="conversationFilter === channel ? 'solid' : 'ghost'"
            :disabled="selectionLocked"
            :label="channelLabel(channel)"
            @click="conversationFilter = channel"
          />
        </div>
        <div class="grid gap-2">
          <button
            v-for="group in shownGroups"
            :key="group.key"
            type="button"
            :disabled="selectionLocked"
            :aria-pressed="activeConversation?.key === group.key"
            class="min-w-0 rounded-lg border p-3 text-start"
            :class="
              activeConversation?.key === group.key
                ? 'border-n-blue-6 bg-n-blue-2'
                : 'border-n-weak bg-n-solid-1'
            "
            @click="selectedConversation = group.key"
          >
            <span class="block text-xs font-medium">
              {{ channelLabel(group.channel) }} / {{ groupTitle(group) }}
            </span>
            <span class="mt-1 block truncate text-xs text-n-slate-11">
              {{
                group.latest?.body ||
                group.latest?.content ||
                group.latest?.title ||
                labels.empty
              }}
            </span>
            <time
              class="mt-1 block text-xs text-n-slate-10"
              :datetime="group.latest?.created_at"
            >
              {{ formatTimestamp(group.latest?.created_at, locale) }}
            </time>
          </button>
        </div>
        <p
          v-if="selectionLocked"
          class="mt-3 text-xs text-n-amber-11"
        >
          {{ t('JRC_SERVICE_DESK.REFINEMENT.conversations.draft_lock') }}
        </p>
      </aside>
      <div
        class="min-w-0 grid content-start gap-3"
        :class="
          isConversation
            ? 'rounded-xl border border-n-weak bg-n-solid-1 p-3'
            : ''
        "
      >
        <header
          v-if="isConversation && activeConversation"
          class="flex flex-wrap items-center justify-between gap-2 border-b border-n-weak pb-3 text-sm font-semibold"
        >
          <span>
            {{ channelLabel(activeConversation.channel) }} /
            {{ groupTitle(activeConversation) }}
          </span>
          <RouterLink
            v-if="activeConversationRoute && !selectionLocked"
            :to="activeConversationRoute"
            class="rounded-lg border border-n-blue-6 px-3 py-1.5 text-n-blue-11 hover:bg-n-blue-3"
          >
            {{ t('JRC_SERVICE_DESK.NATIVE.open_conversation') }}
          </RouterLink>
        </header>
        <slot
          v-if="isConversation"
          name="conversation-actions"
          :conversation="activeConversation"
        />
        <div
          ref="threadHistory"
          :class="
            isThread
              ? 'grid max-h-[min(50dvh,32rem)] content-start gap-3 overflow-y-auto pe-2'
              : 'contents'
          "
        >
          <Button
            v-if="isThread && cursor"
            variant="outline"
            size="sm"
            class="justify-self-center"
            :disabled="busy"
            :label="labels.more"
            @click="load(true)"
          />
          <State
            v-if="!['ready', 'empty'].includes(status)"
            :status="status"
            retry
            @retry="load()"
          />
          <p
            v-if="['ready', 'empty'].includes(status) && !displayedItems.length"
            class="py-6 text-center text-sm text-n-slate-11"
          >
            {{ labels.empty }}
          </p>
          <template
            v-for="(row, index) in displayedItems"
            :key="row.key"
          >
            <div
              v-if="
                isThread &&
                threadDay(row.created_at) &&
                threadDay(row.created_at) !==
                  threadDay(displayedItems[index - 1]?.created_at)
              "
              class="my-1 flex items-center gap-3 text-center text-xs text-n-slate-11 before:h-px before:flex-1 before:bg-n-weak after:h-px after:flex-1 after:bg-n-weak"
            >
              {{ threadDay(row.created_at) }}
            </div>
            <article
              class="grid min-w-0 gap-2 rounded-xl"
              :class="[
                compact ? 'p-2' : isThread ? 'px-3 py-2' : 'p-4',
                isThread ? '' : 'border border-n-weak',
                effectiveView === 'notes' || (isThread && privateRow(row))
                  ? 'bg-n-amber-2'
                  : outgoingInteraction(row)
                    ? 'bg-n-blue-2'
                    : isThread
                      ? 'bg-n-solid-2'
                      : 'bg-n-solid-1',
                (isConversation || isThread) && !privateRow(row)
                  ? outgoingInteraction(row)
                    ? 'w-fit max-w-[92%] justify-self-end'
                    : 'w-fit max-w-[92%] justify-self-start'
                  : isThread
                    ? 'w-full'
                    : '',
              ]"
            >
              <div
                v-if="row.kind !== 'event' && !compact"
                class="flex flex-wrap items-start justify-between gap-2 text-xs text-n-slate-11"
              >
                <p>
                  <span class="font-semibold text-n-slate-12">
                    {{
                      row.author?.name ||
                      t('JRC_SERVICE_DESK.COMMON.not_informed')
                    }}
                  </span>
                  <span v-if="!isThread || privateRow(row)">
                    ·
                    {{
                      privateRow(row) && isThread
                        ? t('JRC_SERVICE_DESK.FIELDS.note')
                        : labels.kinds[row.kind]
                    }}
                  </span>
                  <span v-if="rowChannel(row)">
                    · {{ values.channel[rowChannel(row)] }}
                  </span>
                </p>
                <time :datetime="row.created_at">
                  {{ formatTimestamp(row.created_at, locale) }}
                </time>
              </div>
              <p
                v-if="row.visibility && !compact && !isThread"
                class="text-xs font-medium text-n-slate-11"
              >
                {{ values.visibility[row.visibility] }}
              </p>
              <p
                v-if="row.title && !compact"
                class="font-medium text-sm"
              >
                {{ row.title }}
              </p>
              <p
                v-if="row.body && !onlyFiles && !compact"
                class="whitespace-pre-wrap break-words text-sm"
              >
                {{ row.body }}
              </p>
              <p
                v-if="row.comment && !onlyFiles && !compact"
                class="whitespace-pre-wrap text-sm"
              >
                {{ row.comment }}
              </p>
              <HistoryEventCard
                v-if="row.kind === 'event' && row.event_type"
                :event="row"
                :ticket="ticket"
              />
              <p
                v-if="!onlyFiles && !compact && messageState(row)"
                class="text-xs text-n-slate-11"
              >
                {{ messageState(row) }}
              </p>
              <template v-if="row.kind === 'delivery' && !compact">
                <p class="text-sm">
                  {{ values.channel[row.channel] }} ·
                  {{ values.delivery[row.state] }} ·
                  {{ row.recipient }}
                </p>
                <p
                  v-if="row.reason"
                  class="text-xs text-n-amber-11"
                >
                  {{ labels.reasons[row.reason] || labels.unavailable }}
                </p>
                <p
                  v-if="!isConversation"
                  class="whitespace-pre-wrap break-words text-sm"
                >
                  {{ row.content }}
                </p>
                <details class="text-xs text-n-slate-11">
                  <summary class="cursor-pointer">
                    {{ t('JRC_SERVICE_DESK.REDESIGN_DETAIL.delivery_details') }}
                  </summary>
                  <p
                    v-if="isConversation && row.content"
                    class="whitespace-pre-wrap break-words text-sm"
                  >
                    {{ row.content }}
                  </p>
                  <p>
                    {{ labels.attempt }} {{ row.attempt_number }} ·
                    {{ labels.policy_version }} {{ row.policy_version }}
                  </p>
                  <p>
                    {{ labels.provider }} {{ row.provider }} ·
                    {{ labels.receipt }}
                    {{ row.provider_id }}
                  </p>
                  <p>
                    {{
                      formatTimestamp(
                        row.read_at || row.delivered_at || row.sent_at,
                        locale
                      )
                    }}
                  </p>
                </details>
                <NotificationControls
                  :row="row"
                  :ticket="ticket"
                  @updated="
                    load();
                    emit('updated');
                  "
                />
              </template>
              <template v-if="!hideAttachments">
                <div
                  v-for="attachment in [
                    ...(row.attachments || []),
                    ...(row.recordings || []),
                  ]"
                  :key="attachment.id"
                  class="flex flex-wrap items-center justify-between gap-2 rounded-lg bg-n-solid-2 p-3"
                >
                  <div class="min-w-0 flex-1">
                    <p class="break-all text-sm font-medium">
                      {{ attachment.filename }}
                    </p>
                    <p
                      v-if="attachment.byte_size"
                      class="text-xs text-n-slate-11"
                    >
                      {{ fileSize(attachment.byte_size) }} ·
                      {{ attachment.content_type }}
                    </p>
                  </div>
                  <div class="flex flex-wrap gap-1">
                    <Button
                      v-if="canPreview(attachment)"
                      size="xs"
                      color="slate"
                      variant="ghost"
                      :label="t('JRC_SERVICE_DESK.COMMON.preview')"
                      :disabled="attachment.scan_state !== 'clean'"
                      @click="download(row, attachment, true)"
                    />
                    <Button
                      size="xs"
                      color="slate"
                      variant="outline"
                      icon="i-lucide-download"
                      :label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.download')"
                      :disabled="attachment.scan_state !== 'clean'"
                      @click="download(row, attachment)"
                    />
                    <Button
                      v-if="
                        !compact &&
                        row.kind === 'note' &&
                        attachment.permissions?.destroy
                      "
                      size="xs"
                      color="ruby"
                      variant="ghost"
                      icon="i-lucide-trash-2"
                      :label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.delete')"
                      @click="openAction('file', row, attachment)"
                    />
                  </div>
                  <p
                    v-if="attachment.scan_state !== 'clean'"
                    class="w-full text-xs text-n-slate-11"
                  >
                    {{ t('JRC_SERVICE_DESK.COCKPIT.scan_unavailable') }}
                  </p>
                </div>
              </template>
              <p
                v-else-if="row.attachments?.length || row.recordings?.length"
                class="text-xs text-n-slate-11"
              >
                {{ t('JRC_SERVICE_DESK.DETAIL_REVIEW.files_in_panel') }}
              </p>
              <div
                v-if="row.kind === 'note' && !onlyFiles && !compact"
                class="flex flex-wrap gap-2"
              >
                <Button
                  v-if="
                    row.permissions?.update &&
                    ['internal', 'technical_team'].includes(row.visibility)
                  "
                  size="xs"
                  color="slate"
                  variant="ghost"
                  icon="i-lucide-pencil"
                  :label="t('JRC_SERVICE_DESK.COMMON.edit')"
                  @click="openAction('edit', row)"
                />
                <Button
                  v-if="row.permissions?.destroy"
                  size="xs"
                  color="ruby"
                  variant="ghost"
                  icon="i-lucide-trash-2"
                  :label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.delete')"
                  @click="openAction('delete', row)"
                />
                <Button
                  v-if="
                    effectiveView !== 'notes' &&
                    ticket.permissions.add_note &&
                    ['customer', 'public_without_notification'].includes(
                      row.visibility
                    )
                  "
                  size="xs"
                  color="slate"
                  variant="ghost"
                  :label="t('JRC_SERVICE_DESK.COCKPIT.republish')"
                  @click="emit('republish', row)"
                />
              </div>
            </article>
          </template>
          <Button
            v-if="cursor && !isThread"
            variant="outline"
            :disabled="busy"
            :label="labels.more"
            @click="load(true)"
          />
          <p
            v-if="feedback"
            role="status"
            class="text-sm"
          >
            {{ labels[feedback] }}
          </p>
        </div>
        <slot
          v-if="isConversation"
          name="updates"
          :conversation="activeConversation"
        />
        <slot
          v-if="isThread"
          name="reply"
        />
      </div>
    </div>
    <ServiceDeskDialog
      :open="!!action"
      :title="actionTitle"
      :busy="actionBusy"
      @close="action = null"
    >
      <form
        class="grid gap-4"
        @submit.prevent="confirmAction"
      >
        <p class="text-sm">
          {{
            t(
              action?.kind === 'edit'
                ? 'JRC_SERVICE_DESK.REDESIGN_DETAIL.note_edit_help'
                : 'JRC_SERVICE_DESK.REDESIGN_DETAIL.withdraw_help'
            )
          }}
        </p>
        <textarea
          v-if="action?.kind === 'edit'"
          v-model="actionBody"
          required
          maxlength="50000"
          rows="6"
          :aria-label="t('JRC_SERVICE_DESK.FIELDS.note')"
          :disabled="actionBusy"
          class="rounded-lg border border-n-weak bg-n-solid-1 p-3"
        />
        <label class="grid gap-2 text-sm">
          {{ t('JRC_SERVICE_DESK.REDESIGN_DETAIL.reason') }}
          <textarea
            v-model="actionReason"
            required
            minlength="3"
            maxlength="1000"
            rows="3"
            :disabled="actionBusy"
            class="rounded-lg border border-n-weak bg-n-solid-1 p-3"
          />
        </label>
        <p
          v-if="actionError"
          role="alert"
          class="text-sm text-n-ruby-11"
        >
          {{ actionError }}
        </p>
        <Button
          type="submit"
          :color="action?.kind === 'edit' ? 'blue' : 'ruby'"
          :disabled="
            actionBusy ||
            actionReason.trim().length < 3 ||
            (action?.kind === 'edit' && !actionBody.trim())
          "
          :label="
            t(
              action?.kind === 'edit'
                ? 'JRC_SERVICE_DESK.COMMON.save'
                : 'JRC_SERVICE_DESK.REDESIGN_DETAIL.confirm_delete'
            )
          "
        />
      </form>
    </ServiceDeskDialog>
    <ServiceDeskDialog
      :open="!!preview"
      :title="preview?.filename || t('JRC_SERVICE_DESK.COMMON.preview')"
      @close="closePreview"
    >
      <iframe
        v-if="preview?.type === 'application/pdf'"
        :src="preview.url"
        :title="preview.filename"
        sandbox
        class="h-[65vh] w-full rounded-lg border border-n-weak"
      />
      <img
        v-else-if="preview"
        :src="preview.url"
        :alt="preview.filename"
        class="mx-auto max-h-[65vh] max-w-full object-contain"
      />
    </ServiceDeskDialog>
  </section>
</template>
