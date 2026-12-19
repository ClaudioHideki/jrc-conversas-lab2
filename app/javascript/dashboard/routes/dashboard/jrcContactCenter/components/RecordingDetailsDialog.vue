<script setup>
import { useControlDeskView } from '../controlDeskView';
import {
  computed,
  defineAsyncComponent,
  nextTick,
  onMounted,
  ref,
  watch,
} from 'vue';
import { useI18n } from 'vue-i18n';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import CallRecordingPlayer from 'dashboard/components-next/Calls/CallRecordingPlayer.vue';
import RecordingAccessHistory from './RecordingAccessHistory.vue';
import QualityReviewDialog from './QualityReviewDialog.vue';
import RecordingTranscript from './RecordingTranscript.vue';
import RecordingCallContext from './RecordingCallContext.vue';
import RecordingTicketAction from './RecordingTicketAction.vue';
import RecordingLinkedTickets from './RecordingLinkedTickets.vue';
import QualityReviewHistory from './QualityReviewHistory.vue';
import RecordingEndingActions from './RecordingEndingActions.vue';
import RecordingAnalysis from './RecordingAnalysis.vue';
import RecordingManualTasks from './RecordingManualTasks.vue';
import RecordingActionTimeline from './RecordingActionTimeline.vue';
import RecordingInternalShare from './RecordingInternalShare.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  item: { type: Object, required: true },
  capabilities: { type: Object, required: true },
  url: { type: String, default: '' },
  mediaHash: { type: String, default: '' },
  authorizePlayback: { type: Function, required: true },
  formattedDuration: { type: String, default: '' },
  timezone: { type: String, default: '' },
  loading: { type: Boolean, default: false },
  error: { type: String, default: '' },
});

const emit = defineEmits([
  'close',
  'playback',
  'download',
  'playback-error',
  'access-denied',
]);

const RecordingTaskCreate = defineAsyncComponent(
  () => import('./RecordingTaskCreate.vue')
);

const { t, locale } = useI18n();
const dialog = ref(null);
const activeTab = ref('recording');
const showHistory = ref(false);
const showQuality = ref(false);
const showQualityHistory = ref(false);
const showActions = ref(false);
const showTaskCreate = ref(false);
const manualTasksRevision = ref(0);
const qualityReadRevision = ref(0);
const currentTime = ref(0);
const seekRequest = ref(null);
const seekTranscript = target => {
  if (
    !props.capabilities.recordings_listen ||
    !props.url ||
    !target ||
    target.accountId !== String(props.accountId) ||
    target.recordingId !== String(props.item.id) ||
    target.callId !== props.item.unique_id ||
    !/^[0-9a-f]{64}$/.test(props.mediaHash) ||
    target.audioHash !== props.mediaHash ||
    !Number.isFinite(target.seconds) ||
    target.seconds < 0
  )
    return;
  seekRequest.value = { src: props.url, seconds: target.seconds };
};
const updatePosition = position => {
  if (
    props.capabilities.recordings_listen &&
    position.src === props.url &&
    Number.isFinite(position.seconds) &&
    position.seconds >= 0
  )
    currentTime.value = position.seconds;
};
watch(
  () => [
    props.accountId,
    props.item.id,
    props.item.unique_id,
    props.url,
    props.mediaHash,
    props.capabilities.recordings_listen,
  ],
  () => {
    currentTime.value = 0;
    seekRequest.value = null;
  },
  { flush: 'sync' }
);
const closeDetails = () => {
  if (!showTaskCreate.value) emit('close');
};
const createManualTask = () => {
  if (!props.capabilities.recordings_listen) return;
  // Native HTML dialog top-layer must be suspended before the existing
  // Projects modal opens. Keep the selected recording and history mounted.
  showTaskCreate.value = true;
  dialog.value.close();
};
const closeTaskCreate = async () => {
  if (!showTaskCreate.value) return;
  showTaskCreate.value = false;
  manualTasksRevision.value += 1;
  await nextTick();
  if (props.capabilities.recordings_listen) dialog.value?.open();
};
watch(
  () => props.capabilities.audit,
  allowed => {
    if (!allowed) {
      showHistory.value = false;
      if (
        !props.capabilities.recordings_listen &&
        activeTab.value === 'actions'
      )
        activeTab.value = 'recording';
    }
  }
);
watch(
  [
    () => props.accountId,
    () => props.item.id,
    () => props.capabilities.recordings_listen,
  ],
  () => {
    activeTab.value = 'recording';
    showQuality.value = false;
    showQualityHistory.value = false;
    showActions.value = false;
    showTaskCreate.value = false;
  },
  { flush: 'sync' }
);
const labels = computed(() => ({
  AUDIT_HISTORY: t('JRC_CONTACT_CENTER.RECORDINGS.ACCESS_HISTORY.TITLE'),
  QUALITY: t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY'),
  TRANSCRIPT: t('JRC_CONTACT_CENTER.RECORDINGS.TABS.TRANSCRIPT'),
  VOLUME: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.VOLUME'),
  REWIND: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.REWIND'),
  FORWARD: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.FORWARD'),
  CONTEXT: t('JRC_CONTACT_CENTER.RECORDINGS.TABS.CONTEXT'),
  QUALITY_HISTORY: t('JRC_CONTACT_CENTER.QUALITY_HISTORY.TITLE'),
  ACTIONS: t('JRC_CONTACT_CENTER.RECORDINGS.ACTIONS.TITLE'),
  DETAILS: t('JRC_CONTACT_CENTER.RECORDINGS.DETAILS'),
  ANALYSIS_TAB: t('JRC_CONTACT_CENTER.RECORDINGS.TABS.ANALYSIS'),
  RECORDING_TAB: t('JRC_CONTACT_CENTER.RECORDINGS.TABS.RECORDING'),
  ACTIONS_TAB: t('JRC_CONTACT_CENTER.RECORDINGS.TABS.ACTIONS'),
  CALL: t('JRC_CONTACT_CENTER.RECORDINGS.CALL'),
  CALL_ID: t('JRC_CONTACT_CENTER.RECORDINGS.CALL_ID'),
  RECORDING_ID: t('JRC_CONTACT_CENTER.RECORDINGS.RECORDING_ID'),
  NUMBER: t('JRC_CONTACT_CENTER.RECORDINGS.NUMBER'),
  EXTENSION: t('JRC_CONTACT_CENTER.RECORDINGS.EXTENSION'),
  UNIT: t('JRC_CONTACT_CENTER.RECORDINGS.UNIT'),
  QUEUE: t('JRC_CONTACT_CENTER.RECORDINGS.QUEUE'),
  ATTENDANT: t('JRC_CONTACT_CENTER.RECORDINGS.ATTENDANT_TARGET'),
  STARTED: t('JRC_CONTACT_CENTER.RECORDINGS.STARTED'),
  DURATION: t('JRC_CONTACT_CENTER.RECORDINGS.DURATION'),
  NO_MEASUREMENT: t('JRC_CONTACT_CENTER.RECORDINGS.NO_MEASUREMENT'),
  STORAGE_NOT_CONFIRMED: t(
    'JRC_CONTACT_CENTER.RECORDINGS.STORAGE_NOT_CONFIRMED'
  ),
  AVAILABLE: t('JRC_CONTACT_CENTER.RECORDINGS.AVAILABLE'),
  PENDING: t('JRC_CONTACT_CENTER.RECORDINGS.PENDING'),
  LISTEN: t('JRC_CONTACT_CENTER.RECORDINGS.LISTEN'),
  DOWNLOAD: t('JRC_CONTACT_CENTER.RECORDINGS.DOWNLOAD'),
  CLOSE: t('JRC_CONTACT_CENTER.RECORDINGS.CLOSE'),
  MEDIA_ERROR: t('JRC_CONTACT_CENTER.RECORDINGS.MEDIA_ERROR'),
  MEDIA_AUDIT_ERROR: t('JRC_CONTACT_CENTER.RECORDINGS.MEDIA_AUDIT_ERROR'),
  DENIED: t('JRC_CONTACT_CENTER.RECORDINGS.DENIED'),
  ERROR: t('JRC_CONTACT_CENTER.RECORDINGS.ERROR'),
}));
const text = key => labels.value[key];
const available = computed(() => props.item.recording_state === 'requestable');
const tabs = computed(() => [
  ...(props.capabilities.recordings_listen
    ? [
        {
          key: 'analysis',
          label: 'ANALYSIS_TAB',
          color: 'border-n-violet-6 text-n-violet-11',
        },
        {
          key: 'transcript',
          label: 'TRANSCRIPT',
          color: 'border-n-cyan-6 text-n-cyan-11',
        },
      ]
    : []),
  {
    key: 'recording',
    label: 'RECORDING_TAB',
    color: 'border-n-blue-6 text-n-blue-11',
  },
  ...(props.capabilities.recordings_listen
    ? [
        {
          key: 'context',
          label: 'CONTEXT',
          color: 'border-n-teal-6 text-n-teal-11',
        },
      ]
    : []),
  ...(props.capabilities.recordings_listen || props.capabilities.audit
    ? [
        {
          key: 'actions',
          label: 'ACTIONS_TAB',
          color: 'border-n-amber-6 text-n-amber-12 dark:text-n-amber-11',
        },
      ]
    : []),
]);
const identity = (kind, key) =>
  `recording-${props.accountId}-${props.item.id}-${kind}-${key}`;
function selectTab(key) {
  activeTab.value = key;
  if (key === 'actions') {
    showQualityHistory.value = props.capabilities.recordings_listen === true;
    showHistory.value = props.capabilities.audit === true;
    showActions.value =
      props.capabilities.recordings_listen &&
      (props.capabilities.operate || props.capabilities.audit);
  }
}
function navigateTabs(event) {
  const keys = tabs.value.map(tab => tab.key);
  const position = keys.indexOf(activeTab.value);
  let next;
  if (event.key === 'ArrowRight') next = (position + 1) % keys.length;
  else if (event.key === 'ArrowLeft')
    next = (position + keys.length - 1) % keys.length;
  else if (event.key === 'Home') next = 0;
  else if (event.key === 'End') next = keys.length - 1;
  else return;
  event.preventDefault();
  selectTab(keys[next]);
  event.currentTarget.querySelectorAll('[role="tab"]')[next]?.focus();
}

// Only the existing authorized public DTO is presented. No storage URL,
// provider reference, inferred legal retention, or invented integrity status.
const metadata = computed(() => [
  ['CALL', props.item.unique_id],
  ['CALL_ID', props.item.call_session_id],
  ['RECORDING_ID', props.item.id],
  ['NUMBER', props.item.external_number],
  ['EXTENSION', props.item.extension],
  ['UNIT', props.item.unit_name],
  ['QUEUE', props.item.queue_name],
  ['ATTENDANT', props.item.attendant?.name],
  ['STARTED', props.item.started_at],
  ['DURATION', props.formattedDuration],
]);
const formattedStartedAt = computed(() => {
  const value = props.item.started_at;
  if (!value || !props.timezone || !Number.isFinite(Date.parse(value)))
    return value;
  try {
    return new Intl.DateTimeFormat(locale.value.replaceAll('_', '-'), {
      timeZone: props.timezone,
      dateStyle: 'short',
      timeStyle: 'short',
    }).format(new Date(value));
  } catch (failure) {
    // Native Rails time-zone aliases are not all recognized by browser Intl.
    // Keep the exact source timestamp instead of guessing the viewer's zone.
    if (failure instanceof RangeError) return value;
    throw failure;
  }
});
const identityMetadata = computed(() =>
  metadata.value
    .filter(([key]) =>
      [
        'CALL',
        'EXTENSION',
        'UNIT',
        'QUEUE',
        'ATTENDANT',
        'STARTED',
        'DURATION',
      ].includes(key)
    )
    .map(([key, value]) => [
      key,
      key === 'STARTED' ? formattedStartedAt.value : value,
    ])
);
onMounted(() => dialog.value.open());
const inDesk = useControlDeskView();
</script>

<template>
  <Dialog
    ref="dialog"
    :title="text('DETAILS')"
    width="5xl"
    :show-confirm-button="false"
    :show-cancel-button="false"
    :use-form="false"
    :close-on-click-outside="false"
    contained
    @close="closeDetails"
  >
    <div
      class="min-w-0 space-y-4 text-sm text-n-slate-12"
      :class="
        inDesk &&
        'rounded-2xl border border-violet-200 bg-gradient-to-br from-white to-[#f5f3ff] p-3 dark:border-violet-800 dark:from-slate-900 dark:to-[#21153d] [&_h3]:font-bold [&_h3]:text-violet-900 dark:[&_h3]:text-violet-200 [&_[role=tabpanel]]:rounded-xl [&_[role=tabpanel]]:bg-n-solid-2 [&_[role=tabpanel]]:p-3 [&_[role=tabpanel]]:shadow-sm'
      "
      data-recording-selected
    >
      <dl
        class="grid min-w-0 grid-cols-2 gap-3 rounded-xl border border-n-violet-6 bg-n-violet-2 p-3 sm:grid-cols-3"
        data-recording-identity
        :data-account-id="accountId"
        :data-recording-id="item.id"
        :data-call-id="item.unique_id"
        :data-native-timezone="timezone"
      >
        <div
          v-for="[key, value] in identityMetadata"
          :key="key"
          :data-recording-identity-field="key"
          class="min-w-0"
        >
          <dt class="text-xs text-n-slate-11">{{ text(key) }}</dt>
          <dd class="m-0 break-all text-n-slate-12">
            {{ value || text('NO_MEASUREMENT') }}
          </dd>
        </div>
      </dl>
      <RecordingInternalShare
        v-if="capabilities.recordings_share === true"
        :account-id="accountId"
        :recording-id="item.id"
        :call-session-id="item.call_session_id"
        authorized
        @denied="emit('access-denied')"
      />
      <nav
        class="flex flex-wrap gap-2"
        role="tablist"
        :aria-label="text('DETAILS')"
        :class="
          inDesk &&
          'rounded-xl border border-violet-200 bg-n-solid-2 p-1 shadow-sm dark:border-violet-800 [&>button]:flex-auto [&>button]:text-center [&_[aria-selected=true]]:bg-gradient-to-b [&_[aria-selected=true]]:from-violet-600 [&_[aria-selected=true]]:to-indigo-800 [&_[aria-selected=true]]:!text-white'
        "
        data-recording-tabs
        @keydown="navigateTabs"
      >
        <button
          v-for="tab in tabs"
          :id="identity('tab', tab.key)"
          :key="tab.key"
          type="button"
          role="tab"
          :aria-controls="identity('panel', tab.key)"
          :aria-selected="activeTab === tab.key"
          :tabindex="activeTab === tab.key ? 0 : -1"
          :class="[
            tab.color,
            activeTab === tab.key
              ? 'bg-n-alpha-2 ring-1 ring-current'
              : 'bg-n-solid-1',
          ]"
          class="min-w-0 rounded-lg border px-3 py-2 text-left text-sm font-medium"
          :data-recording-analysis-open="tab.key === 'analysis' ? '' : null"
          :data-recording-audio-open="tab.key === 'recording' ? '' : null"
          :data-recording-transcript-open="tab.key === 'transcript' ? '' : null"
          :data-recording-context-open="tab.key === 'context' ? '' : null"
          :data-recording-quality-history-open="
            tab.key === 'actions' && capabilities.recordings_listen ? '' : null
          "
          :data-recording-actions-open="
            tab.key === 'actions' &&
            capabilities.recordings_listen &&
            (capabilities.operate || capabilities.audit)
              ? ''
              : null
          "
          :data-recording-audit-open="
            tab.key === 'actions' && capabilities.audit ? '' : null
          "
          @click="selectTab(tab.key)"
        >
          {{ text(tab.label) }}
        </button>
      </nav>
      <RecordingAnalysis
        :class="
          inDesk &&
          '[&_section]:rounded-xl [&_section]:border-violet-200 [&_section]:bg-n-solid-2 [&_section]:shadow-sm dark:[&_section]:border-violet-800'
        "
        v-if="activeTab === 'analysis' && capabilities.recordings_listen"
        :id="identity('panel', 'analysis')"
        :key="`${accountId}-${item.id}-${qualityReadRevision}`"
        role="tabpanel"
        :aria-labelledby="identity('tab', 'analysis')"
        :account-id="accountId"
        :recording-id="item.id"
      />
      <div
        v-if="activeTab === 'recording'"
        :id="identity('panel', 'recording')"
        role="tabpanel"
        :aria-labelledby="identity('tab', 'recording')"
        class="space-y-4"
      >
        <dl class="grid min-w-0 grid-cols-1 gap-3 sm:grid-cols-2">
          <div v-for="[key, value] in metadata" :key="key" class="min-w-0">
            <dt class="text-xs text-n-slate-11">{{ text(key) }}</dt>
            <dd class="break-all">{{ value || text('NO_MEASUREMENT') }}</dd>
          </div>
        </dl>
        <p class="text-n-slate-11">
          {{ text(available ? 'AVAILABLE' : 'PENDING') }}
        </p>
        <p class="rounded-lg border border-n-weak p-3 text-n-slate-11">
          {{ text('STORAGE_NOT_CONFIRMED') }}
        </p>
      </div>
      <p v-if="error" role="alert" class="break-words text-n-ruby-11">
        {{ text(error) }}
      </p>
      <div class="flex flex-wrap gap-2">
        <button
          v-if="capabilities.recordings_listen"
          type="button"
          :disabled="loading || !available"
          class="rounded-lg border border-n-violet-6 px-3 py-2 text-n-violet-11"
          data-recording-listen
          @click="emit('playback')"
        >
          {{ text('LISTEN') }}
        </button>
        <button
          v-if="capabilities.recordings_download"
          type="button"
          :disabled="loading || !available"
          class="rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11"
          data-recording-download
          @click="emit('download')"
        >
          {{ text('DOWNLOAD') }}
        </button>
      </div>
      <button
        v-if="capabilities.recordings_listen"
        type="button"
        class="rounded-lg border border-n-violet-6 px-3 py-2 text-n-violet-11"
        data-recording-quality-open
        @click="showQuality = true"
      >
        {{ text('QUALITY') }}
      </button>
      <RecordingTranscript
        v-if="activeTab === 'transcript' && capabilities.recordings_listen"
        :id="identity('panel', 'transcript')"
        :key="`${accountId}-${item.id}`"
        role="tabpanel"
        :aria-labelledby="identity('tab', 'transcript')"
        :account-id="accountId"
        :recording-id="item.id"
        :call-id="item.unique_id"
        :media-hash="mediaHash"
        :current-time="currentTime"
        @seek="seekTranscript"
      />
      <CallRecordingPlayer
        v-if="url && capabilities.recordings_listen"
        :key="url"
        :src="url"
        :fallback-duration="item.talk_duration_seconds || 0"
        :can-download="false"
        :volume-label="text('VOLUME')"
        :rewind-label="text('REWIND')"
        :forward-label="text('FORWARD')"
        :before-playback="authorizePlayback"
        :seek-request="seekRequest"
        @position-change="updatePosition"
        @error="emit('playback-error')"
      />
      <RecordingCallContext
        :class="
          inDesk &&
          '[&>dl]:rounded-xl [&>dl]:bg-violet-50 [&>dl]:p-3 [&>section]:shadow-sm dark:[&>dl]:bg-violet-950'
        "
        v-if="activeTab === 'context' && capabilities.recordings_listen"
        :id="identity('panel', 'context')"
        :key="`${accountId}-${item.id}`"
        role="tabpanel"
        :aria-labelledby="identity('tab', 'context')"
        :account-id="accountId"
        :recording-id="item.id"
        :call-session-id="item.call_session_id"
        :call-id="item.unique_id"
        :timezone="timezone"
        :operational-context-allowed="capabilities.operate === true"
        :analysis-context-allowed="capabilities.recordings_listen === true"
      />
      <section
        v-if="activeTab === 'actions'"
        :class="
          inDesk &&
          '[&>section]:rounded-xl [&>section]:border-violet-200 [&>section]:bg-n-solid-2 [&>section]:shadow-sm dark:[&>section]:border-violet-800'
        "
        :id="identity('panel', 'actions')"
        role="tabpanel"
        :aria-labelledby="identity('tab', 'actions')"
        class="space-y-4"
      >
        <RecordingManualTasks
          v-if="capabilities.recordings_listen"
          :key="`${accountId}-${item.id}`"
          :account-id="accountId"
          :recording-id="item.id"
          :call-session-id="item.call_session_id"
          :call-id="item.unique_id"
          :authority-key="JSON.stringify([accountId, item.id, capabilities])"
          :revision="manualTasksRevision"
          @create="createManualTask"
        />
        <RecordingTicketAction
          v-if="capabilities.recordings_listen && capabilities.operate"
          :key="`ticket-${accountId}-${item.id}`"
          :account-id="accountId"
          :recording-id="item.id"
          :call-session-id="item.call_session_id"
          :call-id="item.unique_id"
          enabled
        />
        <RecordingLinkedTickets
          v-if="capabilities.recordings_listen"
          :key="`linked-tickets-${accountId}-${item.id}`"
          :account-id="accountId"
          :recording-id="item.id"
          :call-session-id="item.call_session_id"
          :call-id="item.unique_id"
          :authority-key="JSON.stringify([accountId, item.id, capabilities])"
        />
        <RecordingActionTimeline
          v-if="capabilities.recordings_listen"
          :key="`timeline-${accountId}-${item.id}`"
          :account-id="accountId"
          :recording-id="item.id"
          :call-session-id="item.call_session_id"
          :call-id="item.unique_id"
          :authority-key="JSON.stringify([accountId, item.id, capabilities])"
          :revision="qualityReadRevision + manualTasksRevision"
        />
        <QualityReviewHistory
          v-if="showQualityHistory && capabilities.recordings_listen"
          :key="`${accountId}-${item.id}-${qualityReadRevision}`"
          :account-id="accountId"
          :recording-id="item.id"
        />
        <RecordingEndingActions
          v-if="
            showActions &&
            capabilities.recordings_listen &&
            (capabilities.operate || capabilities.audit)
          "
          :key="`${accountId}-${item.id}`"
          :account-id="accountId"
          :recording-id="item.id"
          :call-session-id="item.call_session_id"
          :call-id="item.unique_id"
          :authority-key="JSON.stringify([accountId, item.id, capabilities])"
        />
        <RecordingAccessHistory
          v-if="showHistory && capabilities.audit"
          :key="`${accountId}-${item.id}`"
          :account-id="accountId"
          :recording-id="item.id"
        />
      </section>
      <button
        type="button"
        class="rounded-lg border border-n-weak px-3 py-2 text-n-slate-12"
        data-recording-close
        @click="dialog.close()"
      >
        {{ text('CLOSE') }}
      </button>
    </div>
  </Dialog>
  <RecordingTaskCreate
    v-if="showTaskCreate && capabilities.recordings_listen"
    :key="`${accountId}-${item.id}`"
    :account-id="accountId"
    :recording-id="item.id"
    :authority-key="JSON.stringify([accountId, item.id, capabilities])"
    @close="closeTaskCreate"
  />
  <QualityReviewDialog
    v-if="showQuality && capabilities.recordings_listen"
    :key="`${accountId}-${item.id}`"
    :account-id="accountId"
    :recording="item"
    :formatted-duration="formattedDuration"
    @close="showQuality = false"
    @saved="qualityReadRevision += 1"
  />
</template>
