<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import videoConferenceMessages from 'dashboard/i18n/locale/en/videoConference.json';
import JrcMeetingsAPI from 'dashboard/api/jrcMeetings';

const props = defineProps({
  accountId: { type: String, required: true },
  meetingId: { type: String, required: true },
});
defineEmits(['close']);
const { t } = useI18n({ useScope: 'local', fallbackLocale: 'en', messages: { en: videoConferenceMessages } });
const label = key => t(`VIDEO_CONFERENCE.MEET.MINUTES.${key}`);
const meetLabel = key => t(`VIDEO_CONFERENCE.MEET.${key}`);
const recordings = ref([]);
const selected = ref(null);
const job = ref(null);
const loading = ref(false);
const error = ref(false);
const pdfError = ref(false);
const permanentErrors = ['NO_AUDIO', 'NO_SPEECH', 'RECORDING_TOO_LARGE', 'RECORDING_TOO_LONG'];

const recordingDate = value => {
  const stamp = Number(value);
  return stamp ? new Intl.DateTimeFormat('pt-BR', { dateStyle: 'short', timeStyle: 'short' }).format(stamp < 1e12 ? stamp * 1000 : stamp) : '';
};

const loadRecordings = async () => {
  loading.value = true;
  error.value = false;
  selected.value = null;
  job.value = null;
  try {
    const { data } = await JrcMeetingsAPI.minutesRecordings(props.accountId, props.meetingId);
    recordings.value = data.items;
  } catch {
    recordings.value = [];
    error.value = true;
  } finally {
    loading.value = false;
  }
};

const loadMinutes = async (recording, generate = false) => {
  loading.value = true;
  error.value = false;
  pdfError.value = false;
  selected.value = recording;
  job.value = null;
  try {
    const { data } = await JrcMeetingsAPI.minutes(props.accountId, props.meetingId, recording.record_id, generate);
    job.value = data.item;
  } catch {
    error.value = true;
  } finally {
    loading.value = false;
  }
};

const downloadPdf = async () => {
  const { record_id: recordId } = selected.value;
  pdfError.value = false;
  try {
    const { data } = await JrcMeetingsAPI.minutesPdf(props.accountId, props.meetingId, recordId);
    const url = URL.createObjectURL(data);
    const link = document.createElement('a');
    link.href = url;
    link.download = `JRC-Meet-Ata-${recordId}.pdf`;
    link.click();
    setTimeout(() => URL.revokeObjectURL(url), 30000);
  } catch {
    pdfError.value = true;
  }
};

onMounted(loadRecordings);
</script>

<template>
  <section class="space-y-3 rounded-lg border border-n-weak bg-n-solid-1 p-4 text-sm">
    <div class="flex flex-wrap items-center justify-between gap-2">
      <h3 class="font-semibold">{{ label('TITLE') }}</h3>
      <div class="flex gap-2">
        <button type="button" :disabled="loading" class="rounded border border-n-weak p-2" @click="loadRecordings">
          {{ label(selected ? 'BACK' : 'REFRESH_LIST') }}
        </button>
        <button type="button" class="rounded border border-n-weak p-2" @click="$emit('close')">
          {{ meetLabel('CLOSE') }}
        </button>
      </div>
    </div>
    <p v-if="loading" role="status">{{ label('LOADING') }}</p>
    <p v-else-if="error" role="alert">{{ label('ERROR') }}</p>
    <template v-else-if="selected">
      <div v-if="job?.status === 'READY'" class="space-y-3 break-words">
        <p>{{ label('REVIEW') }}</p>
        <button type="button" class="rounded bg-n-blue-9 p-2 text-white" @click="downloadPdf">
          {{ label('DOWNLOAD_PDF') }}
        </button>
        <p v-if="pdfError" role="alert">{{ label('PDF_ERROR') }}</p>
        <div><h4 class="font-semibold">{{ label('SUMMARY') }}</h4><p>{{ job.minutes.summary }}</p></div>
        <div v-for="[heading, values] in [['TOPICS', job.minutes.topics], ['DECISIONS', job.minutes.decisions], ['OPEN', job.minutes.open_questions]]" :key="heading">
          <h4 class="font-semibold">{{ label(heading) }}</h4>
          <ul v-if="values.length" class="list-disc pl-5"><li v-for="(value, index) in values" :key="index">{{ value }}</li></ul>
          <p v-else>{{ label('UNSET') }}</p>
        </div>
        <div>
          <h4 class="font-semibold">{{ label('ACTIONS') }}</h4>
          <ul v-if="job.minutes.actions.length" class="list-disc pl-5">
            <li v-for="(action, index) in job.minutes.actions" :key="index">
              {{ action.action }}<br />
              {{ label('OWNER') }} · {{ action.owner || label('UNSET') }}<br />
              {{ label('DEADLINE') }} · {{ action.deadline || label('UNSET') }}
            </li>
          </ul>
          <p v-else>{{ label('UNSET') }}</p>
        </div>
        <details>
          <summary class="cursor-pointer font-semibold">{{ label('TRANSCRIPT') }}</summary>
          <pre class="max-h-96 overflow-auto whitespace-pre-wrap font-sans">{{ job.transcript }}</pre>
        </details>
      </div>
      <div v-else-if="job?.status === 'QUEUED' || job?.status === 'PROCESSING'" class="space-y-2">
        <p role="status">{{ label('PENDING') }}</p>
        <button type="button" class="rounded border border-n-weak p-2" @click="loadMinutes(selected)">
          {{ label('CHECK') }}
        </button>
      </div>
      <template v-else>
        <p v-if="job?.status === 'FAILED'" role="status">{{ label('FAILED') }}</p>
        <template v-if="!job || (job.attempts < 3 && !permanentErrors.includes(job.error_code))">
          <p>{{ label('CONSENT') }}</p>
          <button type="button" class="rounded bg-n-blue-9 p-2 text-white" @click="loadMinutes(selected, true)">
            {{ label('CONFIRM') }}
          </button>
        </template>
      </template>
    </template>
    <p v-else-if="!recordings.length">{{ label('EMPTY') }}</p>
    <ul v-else class="divide-y divide-n-weak">
      <li v-for="recording in recordings" :key="recording.record_id" class="flex flex-wrap items-center justify-between gap-2 py-2">
        <span>{{ recording.title }} · {{ recordingDate(recording.creation_time) }}</span>
        <button v-if="recording.can_generate_minutes" type="button" class="rounded border border-n-weak p-2" @click="loadMinutes(recording)">
          {{ label(recording.minutes_status === 'READY' ? 'VIEW' : recording.minutes_status ? 'CHECK' : 'GENERATE') }}
        </button>
        <span v-else>{{ label('ENDED') }}</span>
      </li>
    </ul>
  </section>
</template>
