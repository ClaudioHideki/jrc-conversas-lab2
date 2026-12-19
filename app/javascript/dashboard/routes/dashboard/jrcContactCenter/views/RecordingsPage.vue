<script setup>
import { useControlDeskView } from '../controlDeskView';
import { computed } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import RecordingDetailsDialog from '../components/RecordingDetailsDialog.vue';
import RecordingQualitySummary from '../components/RecordingQualitySummary.vue';
import RecordingReportExport from '../components/RecordingReportExport.vue';
import RecordingCustomerFilter from '../components/RecordingCustomerFilter.vue';
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import AcwRuleTarget from '../components/AcwRuleTarget.vue';
import { useScopedRecordings } from '../composables/useScopedRecordings';
import { useRecordingArchive } from '../composables/useRecordingArchive';

const route = useRoute();
const router = useRouter();
const { t } = useI18n();
const accountId = computed(() => route.params.accountId);
const user = useMapGetter('getCurrentUser');
const actorScope = computed(() => {
  const member = user.value?.accounts?.find(
    row => String(row.id) === String(accountId.value)
  );
  return JSON.stringify([
    user.value?.id,
    user.value?.type,
    accountMembershipAccess(member),
  ]);
});
const state = useScopedRecordings({
  accountId,
  actorScope,
  routeQuery: computed(() => route.query),
  replaceQuery: query => router.replace({ query }),
});
const {
  items,
  meta,
  period,
  appliedReportCriteria,
  summary,
  archiveLimits,
  qualitySummary,
  qualityMode,
  sentiment,
  observedAt,
  filters,
  page,
  capabilities,
  loading,
  mediaLoading,
  error,
  mediaError,
  selected,
  url,
} = state;
const archiveAllowed = computed(
  () => capabilities.value.recordings_download === true && !qualityMode.value
);
const archive = useRecordingArchive({
  accountId,
  actorScope,
  rows: items,
  allowed: archiveAllowed,
  limits: archiveLimits,
  loading,
  onDenied: state.denyAccess,
});
const archiveDialog = archive.dialog;
const archiveLabels = {
  CALL_ROW: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.CALL_ROW', values),
  SELECT: values => t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.SELECT', values),
  SELECT_CALL: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.SELECT_CALL', values),
  SELECTED: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.SELECTED', values),
  OPEN: values => t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.OPEN', values),
  TITLE: values => t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.TITLE', values),
  DOWNLOAD: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.DOWNLOAD', values),
  PAGE_LOCAL: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.PAGE_LOCAL', values),
  EXPLANATION: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.EXPLANATION', values),
  LIMITS: values => t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.LIMITS', values),
  REVIEWED: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.REVIEWED', values),
  LOADING: values => t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.LOADING', values),
  DELIVERED: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.DELIVERED', values),
  CHANGED: values => t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.CHANGED', values),
  INVALID_RESPONSE: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.INVALID_RESPONSE', values),
  LIMIT_OR_INPUT: values =>
    t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.LIMIT_OR_INPUT', values),
  FAILED: values => t('JRC_CONTACT_CENTER.RECORDING_ARCHIVE.FAILED', values),
};
const archiveCopy = (key, values = {}) => archiveLabels[key](values);
const attendantCriteria = computed(() => {
  const criteria = { ...filters.value };
  delete criteria.attendant_id;
  delete criteria.q;
  return criteria;
});
const labels = computed(() => ({
  TITLE: t('JRC_CONTACT_CENTER.RECORDINGS.TITLE'),
  INTRO: t('JRC_CONTACT_CENTER.RECORDINGS.INTRO'),
  SCOPE: t('JRC_CONTACT_CENTER.RECORDINGS.SCOPE'),
  FROM: t('JRC_CONTACT_CENTER.RECORDINGS.FROM'),
  TO: t('JRC_CONTACT_CENTER.RECORDINGS.TO'),
  SEARCH: t('JRC_CONTACT_CENTER.RECORDINGS.SEARCH'),
  UNIT: t('JRC_CONTACT_CENTER.RECORDINGS.UNIT'),
  QUEUE: t('JRC_CONTACT_CENTER.RECORDINGS.QUEUE'),
  ATTENDANT: t('JRC_CONTACT_CENTER.RECORDINGS.ATTENDANT_TARGET'),
  UNKNOWN_ATTENDANT: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.UNKNOWN'),
  APPLY: t('JRC_CONTACT_CENTER.RECORDINGS.APPLY'),
  CLEAR: t('JRC_CONTACT_CENTER.RECORDINGS.CLEAR'),
  REFRESH: t('JRC_CONTACT_CENTER.RECORDINGS.REFRESH'),
  CALL: t('JRC_CONTACT_CENTER.RECORDINGS.CALL'),
  NUMBER: t('JRC_CONTACT_CENTER.RECORDINGS.NUMBER'),
  STARTED: t('JRC_CONTACT_CENTER.RECORDINGS.STARTED'),
  DURATION: t('JRC_CONTACT_CENTER.RECORDINGS.DURATION'),
  DETAILS: t('JRC_CONTACT_CENTER.RECORDINGS.DETAILS'),
  LISTEN: t('JRC_CONTACT_CENTER.RECORDINGS.LISTEN'),
  DOWNLOAD: t('JRC_CONTACT_CENTER.RECORDINGS.DOWNLOAD'),
  CLOSE: t('JRC_CONTACT_CENTER.RECORDINGS.CLOSE'),
  EMPTY: t('JRC_CONTACT_CENTER.RECORDINGS.EMPTY'),
  LOADING: t('JRC_CONTACT_CENTER.RECORDINGS.LOADING'),
  ERROR: t('JRC_CONTACT_CENTER.RECORDINGS.ERROR'),
  INVALID_LINK: t('RECORDING_INTERNAL_SHARE.INVALID_LINK'),
  LINK_CHANGED: t('RECORDING_INTERNAL_SHARE.LINK_CHANGED'),
  INVALID_RANGE: t('JRC_CONTACT_CENTER.RECORDINGS.INVALID_RANGE'),
  DENIED: t('JRC_CONTACT_CENTER.RECORDINGS.DENIED'),
  MEDIA_ERROR: t('JRC_CONTACT_CENTER.RECORDINGS.MEDIA_ERROR'),
  MEDIA_AUDIT_ERROR: t('JRC_CONTACT_CENTER.RECORDINGS.MEDIA_AUDIT_ERROR'),
  PENDING: t('JRC_CONTACT_CENTER.RECORDINGS.PENDING'),
  AVAILABLE: t('JRC_CONTACT_CENTER.RECORDINGS.AVAILABLE'),
  PREVIOUS: t('JRC_CONTACT_CENTER.RECORDINGS.PREVIOUS'),
  NEXT: t('JRC_CONTACT_CENTER.RECORDINGS.NEXT'),
  NO_MEASUREMENT: t('JRC_CONTACT_CENTER.RECORDINGS.NO_MEASUREMENT'),
  QUALITY_RANGE_TOO_LARGE: t(
    'JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.RANGE_TOO_LARGE'
  ),
  QUALITY_UNAVAILABLE: t(
    'JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.UNAVAILABLE'
  ),
  QUALITY_CHANGED: t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.CHANGED'),
}));
const copy = key => labels.value[key];
const resultFilters = computed(() => [
  {
    key: 'status',
    label: t('JRC_CONTACT_CENTER.RECORDINGS.RESULT_FILTER'),
    options: [
      {
        value: 'answered',
        label: t('JRC_CONTACT_CENTER.RECORDINGS.RESULT_ANSWERED'),
      },
      {
        value: 'unanswered',
        label: t('JRC_CONTACT_CENTER.RECORDINGS.RESULT_UNANSWERED'),
      },
      { value: 'busy', label: t('JRC_CONTACT_CENTER.RECORDINGS.RESULT_BUSY') },
      {
        value: 'congestion',
        label: t('JRC_CONTACT_CENTER.RECORDINGS.RESULT_CONGESTION'),
      },
      {
        value: 'unknown',
        label: t('JRC_CONTACT_CENTER.RECORDINGS.RESULT_UNKNOWN'),
      },
    ],
  },
  {
    key: 'direction',
    label: t('JRC_CONTACT_CENTER.RECORDINGS.DIRECTION_FILTER'),
    options: [
      {
        value: 'inbound',
        label: t('JRC_CONTACT_CENTER.RECORDINGS.DIRECTION_INBOUND'),
      },
      {
        value: 'outbound',
        label: t('JRC_CONTACT_CENTER.RECORDINGS.DIRECTION_OUTBOUND'),
      },
      {
        value: 'local',
        label: t('JRC_CONTACT_CENTER.RECORDINGS.DIRECTION_LOCAL'),
      },
      { value: 'api', label: t('JRC_CONTACT_CENTER.RECORDINGS.DIRECTION_API') },
      {
        value: 'unknown',
        label: t('JRC_CONTACT_CENTER.RECORDINGS.DIRECTION_UNKNOWN'),
      },
    ],
  },
]);
const qualityLabels = computed(() => ({
  positivo: t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.POSITIVE'),
  neutro: t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.NEUTRAL'),
  negativo: t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.NEGATIVE'),
  unclassified: t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.UNCLASSIFIED'),
  without_analysis: t(
    'JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.WITHOUT_ANALYSIS'
  ),
}));
const periodDuration = computed(() => {
  const seconds = summary.value?.duration_seconds;
  if (seconds === null || seconds === undefined)
    return t('JRC_CONTACT_CENTER.RECORDINGS.SUMMARY.NO_DURATION');
  return [
    Math.floor(seconds / 3600),
    Math.floor((seconds % 3600) / 60),
    seconds % 60,
  ]
    .map(value => String(value).padStart(2, '0'))
    .join(':');
});
const duration = value =>
  Number.isFinite(value) && value >= 0
    ? `${Math.floor(value / 60)}:${String(value % 60).padStart(2, '0')}`
    : copy('NO_MEASUREMENT');
const inDesk = useControlDeskView();
</script>

<template>
  <section
    :key="`${accountId}-${actorScope}`"
    class="min-w-0 space-y-4 p-4 text-n-slate-12 sm:p-6"
    :class="
      inDesk &&
      '[&_thead]:bg-blue-50 dark:[&_thead]:bg-blue-950 [&_tbody>tr]:border-b [&_tbody>tr]:border-n-weak [&_tbody>tr:hover]:bg-n-blue-2'
    "
    data-scoped-recordings
  >
    <header
      class="flex flex-wrap items-start justify-between gap-3"
      :class="
        qualityMode
          ? 'rounded-2xl bg-gradient-to-r from-violet-700 to-indigo-700 p-5 text-white'
          : inDesk
            ? 'rounded-2xl border border-blue-200 bg-gradient-to-br from-white to-[#f1f6ff] p-4 shadow-[0_3px_8px_#174fc51f] dark:border-blue-800 dark:from-slate-900 dark:to-blue-950 [&_h1]:text-2xl [&_h1]:font-extrabold'
            : ''
      "
      data-recording-header
    >
      <div class="min-w-0">
        <h1
          class="flex items-center gap-2 text-xl font-semibold"
          :class="qualityMode ? 'text-white' : 'text-n-slate-12'"
        >
          <Icon
            icon="i-lucide-mic"
            class="size-6"
            :class="qualityMode ? 'text-white' : 'text-n-violet-11'"
          />{{
            qualityMode
              ? t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.TITLE')
              : copy('TITLE')
          }}
        </h1>
        <p
          class="mt-1 text-sm"
          :class="qualityMode ? 'text-white/90' : 'text-n-slate-11'"
        >
          {{
            qualityMode
              ? t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.INTRO')
              : copy('INTRO')
          }}
        </p>
      </div>
      <button
        type="button"
        :disabled="loading"
        class="rounded-lg border px-3 py-2"
        :class="
          qualityMode
            ? 'border-white/60 text-white'
            : 'border-n-blue-6 text-n-blue-11'
        "
        @click="state.load"
      >
        {{ copy('REFRESH') }}
      </button>
    </header>
    <p
      class="rounded-lg border border-n-blue-6 bg-n-blue-2 p-3 text-sm text-n-blue-11"
    >
      {{ copy('SCOPE') }}
    </p>
    <div
      v-if="capabilities.recordings_listen"
      role="group"
      class="flex flex-wrap gap-2"
      :aria-label="t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.NAV')"
    >
      <button
        type="button"
        :aria-pressed="!qualityMode"
        :disabled="loading"
        class="rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11"
        data-recordings-mode="recordings"
        @click="state.changeMode(false)"
      >
        {{ copy('TITLE') }}
      </button>
      <button
        type="button"
        :aria-pressed="qualityMode"
        :disabled="loading"
        class="rounded-lg border border-n-violet-6 px-3 py-2 text-n-violet-11"
        data-recordings-mode="quality"
        @click="state.changeMode(true)"
      >
        {{ t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.TITLE') }}
      </button>
    </div>
    <form
      class="grid min-w-0 grid-cols-1 gap-3 rounded-xl border border-n-weak bg-n-solid-1 p-4 sm:grid-cols-2 xl:grid-cols-3"
      @submit.prevent="state.apply"
    >
      <label class="min-w-0 text-sm">
        {{ copy('FROM') }}
        <input
          v-model="filters.from"
          type="date"
          data-recordings-from
          class="mt-1 block w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-2 p-2 [color-scheme:light] dark:[color-scheme:dark]"
        />
      </label>
      <label class="min-w-0 text-sm">
        {{ copy('TO') }}
        <input
          v-model="filters.to"
          type="date"
          data-recordings-to
          class="mt-1 block w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-2 p-2 [color-scheme:light] dark:[color-scheme:dark]"
        />
      </label>
      <label class="min-w-0 text-sm">
        {{ copy('SEARCH') }}
        <input
          v-model="filters.q"
          type="search"
          maxlength="100"
          data-recordings-search
          class="mt-1 block w-full rounded-lg border border-n-weak bg-n-solid-2 p-2"
        />
      </label>
      <RecordingCustomerFilter
        v-if="capabilities.recordings_view === true"
        v-model="filters.contact_id"
        :account-id="accountId"
        :disabled="loading"
      />
      <RecordingCustomerFilter
        v-if="capabilities.recordings_view === true"
        v-model="filters.customer_company_id"
        kind="company"
        :account-id="accountId"
        :disabled="loading"
      />
      <div v-if="capabilities.recordings_view === true" class="min-w-0 text-sm">
        {{ copy('UNIT') }}
        <AcwRuleTarget
          v-model="filters.unit_id"
          :account-id="accountId"
          scope="unit"
          :required="false"
        />
      </div>
      <div v-if="capabilities.recordings_view === true" class="min-w-0 text-sm">
        {{ copy('QUEUE') }}
        <AcwRuleTarget
          v-model="filters.queue_id"
          :account-id="accountId"
          scope="queue"
          :required="false"
        />
      </div>
      <div
        v-if="capabilities.recordings_view === true"
        class="min-w-0 text-sm"
        data-recording-attendant-filter
      >
        {{ t('JRC_CONTACT_CENTER.RECORDINGS.ATTENDANT_TARGET') }}
        <AcwRuleTarget
          v-model="filters.attendant_id"
          :account-id="accountId"
          scope="recording_attendant"
          :criteria="attendantCriteria"
          :disabled="loading"
          :required="false"
          @access-denied="state.denyAccess"
        />
        <p class="text-xs text-n-slate-11">
          {{ t('JRC_CONTACT_CENTER.RECORDINGS.ATTENDANT_SCOPE') }}
        </p>
      </div>
      <div
        v-if="
          capabilities.recordings_view === true &&
          capabilities.recording_team_filter === true
        "
        class="min-w-0 text-sm"
        data-recording-team-filter
      >
        {{ t('JRC_CONTACT_CENTER.RECORDINGS.TEAM_TARGET') }}
        <AcwRuleTarget
          v-model="filters.team_id"
          :account-id="accountId"
          scope="team"
          :disabled="loading"
          :required="false"
        />
        <p class="text-xs text-n-slate-11">
          {{ t('JRC_CONTACT_CENTER.RECORDINGS.TEAM_CURRENT_SCOPE') }}
        </p>
      </div>
      <label
        v-if="
          capabilities.recordings_view === true &&
          capabilities.recording_ticket_filter === true
        "
        class="min-w-0 text-sm"
        data-recording-ticket-filter
      >
        {{ t('JRC_CONTACT_CENTER.RECORDINGS.TICKET_PROTOCOL') }}
        <input
          v-model="filters.ticket_protocol"
          type="search"
          maxlength="20"
          :disabled="loading"
          :placeholder="
            t('JRC_CONTACT_CENTER.RECORDINGS.TICKET_PROTOCOL_PLACEHOLDER')
          "
          class="mt-1 block w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-2 p-2"
        />
        <span class="mt-1 block text-xs text-n-slate-11">
          {{ t('JRC_CONTACT_CENTER.RECORDINGS.TICKET_PROTOCOL_SCOPE') }}
        </span>
      </label>
      <label
        v-for="filter in resultFilters"
        :key="filter.key"
        class="min-w-0 text-sm"
      >
        {{ filter.label }}
        <select
          v-model="filters[filter.key]"
          :data-recordings-filter="filter.key"
          class="mt-1 block w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-2 p-2"
        >
          <option value="">
            {{ t('JRC_CONTACT_CENTER.RECORDINGS.ALL_RESULTS') }}
          </option>
          <option
            v-for="option in filter.options"
            :key="option.value"
            :value="option.value"
          >
            {{ option.label }}
          </option>
        </select>
      </label>
      <div class="flex flex-wrap items-end gap-2">
        <button
          type="submit"
          :disabled="loading"
          class="rounded-lg bg-n-brand px-4 py-2 text-white"
        >
          {{ copy('APPLY') }}
        </button>
        <button
          type="button"
          :disabled="loading"
          class="rounded-lg border border-n-weak px-4 py-2"
          @click="state.clearFilters"
        >
          {{ copy('CLEAR') }}
        </button>
      </div>
    </form>
    <dl
      v-if="summary && period && !loading && !error && !qualityMode"
      class="grid min-w-0 grid-cols-1 gap-3 sm:grid-cols-3"
      :class="
        inDesk && 'rounded-2xl border-blue-200 shadow-md dark:border-blue-800'
      "
      data-recordings-period-summary
    >
      <div
        class="min-w-0 rounded-xl border border-n-violet-6 bg-n-violet-2 p-4"
      >
        <dt class="text-sm text-n-violet-11">
          {{ t('JRC_CONTACT_CENTER.RECORDINGS.SUMMARY.COUNT') }}
        </dt>
        <dd
          class="mt-1 text-2xl font-semibold text-n-slate-12"
          data-recordings-total
        >
          {{ summary.total }}
        </dd>
      </div>
      <div class="min-w-0 rounded-xl border border-n-blue-6 bg-n-blue-2 p-4">
        <dt class="text-sm text-n-blue-11">
          {{ t('JRC_CONTACT_CENTER.RECORDINGS.SUMMARY.DURATION') }}
        </dt>
        <dd
          class="mt-1 break-words text-2xl font-semibold text-n-slate-12"
          data-recordings-duration
        >
          {{ periodDuration }}
        </dd>
        <p class="mt-1 text-sm text-n-slate-11">
          {{
            t('JRC_CONTACT_CENTER.RECORDINGS.SUMMARY.MEASURED', {
              count: summary.duration_measured_count,
            })
          }}
        </p>
      </div>
      <div class="min-w-0 rounded-xl border border-n-weak bg-n-solid-1 p-4">
        <dt class="text-sm text-n-slate-11">
          {{ t('JRC_CONTACT_CENTER.RECORDINGS.SUMMARY.MISSING') }}
        </dt>
        <dd
          class="mt-1 text-2xl font-semibold text-n-slate-12"
          data-recordings-duration-missing
        >
          {{ summary.duration_missing_count }}
        </dd>
      </div>
    </dl>
    <RecordingQualitySummary
      :class="
        inDesk &&
        'rounded-2xl border border-violet-200 bg-n-solid-2 p-4 shadow-md dark:border-violet-800 [&_h2]:text-xl [&_h2]:font-extrabold [&_button]:shadow-sm'
      "
      v-if="qualitySummary && !loading && !error"
      :summary="qualitySummary"
      :sentiment="sentiment"
      :observed-at="observedAt"
      @filter="state.filterSentiment"
    />
    <p v-if="loading" role="status">{{ copy('LOADING') }}</p>
    <p v-else-if="error" role="alert" class="text-n-ruby-11">
      {{ copy(error) }}
    </p>
    <template v-else>
      <p
        v-if="period"
        class="break-words text-sm text-n-slate-11"
        data-recordings-period
      >
        {{
          t('JRC_CONTACT_CENTER.RECORDINGS.PERIOD', {
            from: period.from,
            to: period.to,
            timezone: period.timezone,
            count: meta.total,
          })
        }}
      </p>
      <p v-if="!items.length" class="rounded-lg border border-n-weak p-4">
        {{ copy('EMPTY') }}
      </p>
      <div
        v-if="archiveAllowed && archiveLimits && items.length"
        class="flex min-w-0 flex-wrap items-center gap-3 rounded-lg border border-n-weak p-3 text-sm"
        data-recording-archive-toolbar
      >
        <span>{{
          archiveCopy('SELECTED', { count: archive.ids.value.length })
        }}</span>
        <button
          type="button"
          class="rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11 disabled:opacity-40"
          :disabled="!archive.admitted.value || archive.busy.value"
          data-recording-archive-open
          @click="archive.open"
        >
          {{ archiveCopy('OPEN') }}
        </button>
        <span class="break-words text-n-slate-11">{{
          archiveCopy('PAGE_LOCAL')
        }}</span>
      </div>
      <table
        v-if="items.length"
        class="block w-full border-separate border-spacing-y-2 text-left md:table md:table-fixed md:border-spacing-y-0"
        data-recordings-table
      >
        <caption class="sr-only">
          {{
            copy('TITLE')
          }}
        </caption>
        <thead class="hidden text-xs text-n-slate-11 md:table-header-group">
          <tr>
            <th
              v-if="archiveAllowed && archiveLimits"
              scope="col"
              class="w-16 p-3"
            >
              {{ archiveCopy('SELECT') }}
            </th>
            <th
              v-for="key in [
                'CALL',
                'NUMBER',
                'ATTENDANT',
                'STARTED',
                'DURATION',
                'UNIT',
                'QUEUE',
                'DETAILS',
              ]"
              :key="key"
              scope="col"
              class="p-3"
            >
              {{ copy(key) }}
            </th>
          </tr>
        </thead>
        <tbody class="block space-y-3 md:table-row-group md:space-y-0">
          <tr
            v-for="row in items"
            :key="row.id"
            class="block min-w-0 rounded-xl border border-n-weak bg-n-solid-1 p-3 md:table-row md:rounded-none md:p-0"
            :data-recording-row="row.id"
          >
            <td v-if="archiveAllowed && archiveLimits" class="py-2 md:p-3">
              <label class="flex items-center gap-2 text-sm">
                <input
                  type="checkbox"
                  :checked="archive.selected(row)"
                  :disabled="!archive.selectable(row)"
                  :aria-label="
                    archiveCopy('SELECT_CALL', { id: row.unique_id })
                  "
                  :data-recording-select="row.id"
                  @change="archive.toggle(row)"
                />
                <span class="md:sr-only">{{ archiveCopy('SELECT') }}</span>
              </label>
            </td>
            <td
              v-for="[key, value] in [
                ['CALL', row.unique_id],
                ['NUMBER', row.external_number],
                ['ATTENDANT', row.attendant?.name || copy('UNKNOWN_ATTENDANT')],
                ['STARTED', row.started_at],
                ['DURATION', duration(row.talk_duration_seconds)],
                ['UNIT', row.unit_name],
                ['QUEUE', row.queue_name],
              ]"
              :key="key"
              :data-recording-column="key"
              class="grid min-w-0 grid-cols-[6rem_minmax(0,1fr)] gap-2 py-2 text-sm md:table-cell md:p-3"
            >
              <span class="text-n-slate-11 md:hidden">{{ copy(key) }}</span>
              <span class="break-all">{{
                value || copy('NO_MEASUREMENT')
              }}</span>
            </td>
            <td class="py-2 md:p-3">
              <button
                type="button"
                :disabled="mediaLoading"
                class="rounded-lg border border-n-violet-6 px-3 py-2 text-n-violet-11"
                :data-recording-details="row.id"
                @click="state.select(row)"
              >
                {{ copy('DETAILS') }}
              </button>
              <dl
                v-if="qualityMode && row.quality"
                class="mt-2 break-words text-sm"
                :data-recording-quality="row.id"
              >
                <dt>
                  {{
                    t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.SENTIMENT')
                  }}
                </dt>
                <dd>
                  {{
                    qualityLabels[
                      row.quality.available
                        ? row.quality.sentiment
                        : 'without_analysis'
                    ]
                  }}
                </dd>
                <dt>
                  {{
                    t(
                      'JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.QUALITY_SCORE'
                    )
                  }}
                </dt>
                <dd>
                  {{
                    row.quality.quality_score ??
                    t('JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.NO_SCORE')
                  }}
                </dd>
                <template v-if="row.quality.human_review">
                  <dt class="mt-2 text-n-blue-11">
                    {{
                      t('JRC_CONTACT_CENTER.QUALITY_REVIEW.LATEST_HUMAN_REVIEW')
                    }}
                  </dt>
                  <dd :data-recording-human-review="row.id">
                    {{ t('JRC_CONTACT_CENTER.QUALITY_REVIEW.REVISION') }}
                    {{ row.quality.human_review.revision }}
                  </dd>
                </template>
              </dl>
            </td>
          </tr>
        </tbody>
      </table>
      <nav
        v-if="meta.pages > 1 || page > 1"
        class="flex flex-wrap items-center justify-between gap-3"
        :aria-label="copy('TITLE')"
      >
        <button
          type="button"
          :disabled="page <= 1 || loading"
          class="rounded-lg border border-n-weak px-3 py-2"
          @click="state.changePage(page - 1)"
        >
          {{ copy('PREVIOUS') }}
        </button>
        <span>
          {{
            t('JRC_CONTACT_CENTER.RECORDINGS.PAGE', { page, pages: meta.pages })
          }}
        </span>
        <button
          type="button"
          :disabled="page >= meta.pages || loading"
          class="rounded-lg border border-n-weak px-3 py-2"
          @click="state.changePage(page + 1)"
        >
          {{ copy('NEXT') }}
        </button>
      </nav>
    </template>
    <Dialog
      v-if="archiveAllowed && archiveLimits"
      ref="archiveDialog"
      contained
      :title="archiveCopy('TITLE')"
      :confirm-button-label="archiveCopy('DOWNLOAD')"
      :cancel-button-label="copy('CLOSE')"
      :disable-confirm-button="!archive.canDownload.value"
      :is-loading="archive.busy.value"
      @confirm="archive.download"
      @close="archive.close"
    >
      <div
        class="min-w-0 space-y-3 text-sm text-n-slate-12"
        data-recording-archive-dialog
      >
        <p class="break-words">{{ archiveCopy('EXPLANATION') }}</p>
        <p v-if="archiveLimits" class="break-words text-n-slate-11">
          {{
            archiveCopy('LIMITS', {
              count: archiveLimits.max_entries,
              mib: archiveLimits.max_bytes / 1024 ** 2,
            })
          }}
        </p>
        <ul class="max-h-56 space-y-2 overflow-y-auto">
          <li
            v-for="row in archive.selectedRows.value"
            :key="row.id"
            class="break-words rounded-lg border border-n-weak p-2"
          >
            {{
              archiveCopy('CALL_ROW', {
                id: row.unique_id,
                date: row.started_at,
              })
            }}
          </li>
        </ul>
        <label
          class="flex items-start gap-2 rounded-lg border border-n-weak p-3"
        >
          <input
            v-model="archive.reviewed.value"
            type="checkbox"
            :disabled="archive.busy.value || archive.delivered.value"
            data-recording-archive-reviewed
          />
          <span>{{ archiveCopy('REVIEWED') }}</span>
        </label>
        <p v-if="archive.busy.value" role="status">
          {{ archiveCopy('LOADING') }}
        </p>
        <p
          v-if="archive.delivered.value"
          role="status"
          data-recording-archive-delivered
        >
          {{ archiveCopy('DELIVERED') }}
        </p>
        <p
          v-if="archive.error.value"
          role="alert"
          class="break-words text-n-ruby-11"
        >
          {{ archiveCopy(archive.error.value) }}
        </p>
      </div>
    </Dialog>
    <RecordingReportExport
      :account-id="accountId"
      :actor-scope="actorScope"
      :criteria="appliedReportCriteria"
      :authorized="
        capabilities.reports === true &&
        capabilities.recordings_view === true &&
        !qualityMode
      "
      :disabled="loading || Boolean(error)"
      @denied="state.load"
    />
    <p
      v-if="mediaError && !selected"
      role="alert"
      class="text-sm text-n-ruby-11"
    >
      {{ copy(mediaError) }}
    </p>
    <button
      v-if="error === 'INVALID_LINK' || mediaError === 'LINK_CHANGED'"
      type="button"
      class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
      data-recording-dismiss-link
      @click="state.close"
    >
      {{ t('RECORDING_INTERNAL_SHARE.DISMISS_LINK') }}
    </button>
    <RecordingDetailsDialog
      v-if="selected"
      :key="`${accountId}-${actorScope}-${selected.id}`"
      :account-id="accountId"
      :item="selected"
      :formatted-duration="duration(selected.talk_duration_seconds)"
      :timezone="period?.timezone_identifier || period?.timezone || ''"
      :capabilities="capabilities"
      :url="url"
      :media-hash="state.mediaHash.value"
      :loading="mediaLoading"
      :error="mediaError"
      :authorize-playback="state.authorizePlayback"
      @close="state.close"
      @playback="state.bytes('playback')"
      @download="state.bytes('download')"
      @playback-error="state.playbackFailed"
      @access-denied="state.load"
    />
  </section>
</template>
