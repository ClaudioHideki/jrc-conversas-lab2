<script setup>
import { useControlDeskView } from '../controlDeskView';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import {
  transcriptTimeLabel,
  validTranscriptTiming,
  validSegmentSentiments,
} from '../composables/recordingTranscriptTiming';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  recordingId: { type: [String, Number], required: true },
  callId: { type: String, required: true },
  mediaHash: { type: String, default: '' },
  currentTime: { type: Number, default: 0 },
});
const emit = defineEmits(['seek']);
const { t } = useI18n();
const labels = computed(() => ({
  NO_ANALYSIS: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.NO_ANALYSIS'),
  TITLE: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.TITLE'),
  SEARCH: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.SEARCH'),
  ORIGINAL: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.ORIGINAL'),
  NO_TIMESTAMPS: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.NO_TIMESTAMPS'),
  EMPTY: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.EMPTY'),
  NO_MATCHES: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.NO_MATCHES'),
  SOURCE: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.SOURCE'),
  LOADING: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.LOADING'),
  ERROR: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.ERROR'),
  UNAVAILABLE: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.UNAVAILABLE'),
  DENIED: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.DENIED'),
  RETRY: t('JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.RETRY'),
}));
const source = ref(null);
const loading = ref(false);
const error = ref('');
const query = ref('');
let generation = 0;
const original = computed(() => source.value?.text || '');
const timed = computed(
  () => source.value?.temporal_alignment === 'native_source_timestamps'
);
const synchronized = computed(
  () => timed.value && props.mediaHash === source.value.audio_sha256
);
const estimates = computed(
  () =>
    new Map(
      (source.value?.segment_sentiments || []).map(row => [row.segment_id, row])
    )
);
const sentimentLabels = computed(() => ({
  positivo: t('JRC_CONTACT_CENTER_TRANSCRIPT.SENTIMENT.positivo'),
  neutro: t('JRC_CONTACT_CENTER_TRANSCRIPT.SENTIMENT.neutro'),
  negativo: t('JRC_CONTACT_CENTER_TRANSCRIPT.SENTIMENT.negativo'),
  critico: t('JRC_CONTACT_CENTER_TRANSCRIPT.SENTIMENT.critico'),
  nao_identificado: t(
    'JRC_CONTACT_CENTER_TRANSCRIPT.SENTIMENT.nao_identificado'
  ),
}));
const confidenceLabels = computed(() => ({
  alta: t('JRC_CONTACT_CENTER_TRANSCRIPT.CONFIDENCE.alta'),
  media: t('JRC_CONTACT_CENTER_TRANSCRIPT.CONFIDENCE.media'),
  baixa: t('JRC_CONTACT_CENTER_TRANSCRIPT.CONFIDENCE.baixa'),
}));
const sentimentLabel = segment => {
  const estimate = estimates.value.get(segment.id);
  if (!estimate) return '';
  return t('JRC_CONTACT_CENTER_TRANSCRIPT.SEGMENT_ESTIMATE', {
    sentiment: sentimentLabels.value[estimate.sentiment],
    confidence: confidenceLabels.value[estimate.confidence],
  });
};
const pointFill = segment => {
  const fills = {
    positivo: 'fill-n-teal-9',
    neutro: 'fill-n-slate-9',
    negativo: 'fill-n-amber-9',
    critico: 'fill-n-ruby-9',
    nao_identificado: 'fill-n-slate-7',
  };
  return fills[estimates.value.get(segment.id)?.sentiment] || 'fill-n-slate-7';
};
const audioBindingLabel = computed(() =>
  props.mediaHash
    ? t('JRC_CONTACT_CENTER_TRANSCRIPT.AUDIO_MISMATCH')
    : t('JRC_CONTACT_CENTER_TRANSCRIPT.LOAD_AUDIO')
);
const segments = computed(() => {
  const value = query.value.trim().toLocaleLowerCase('pt-BR');
  return (source.value?.segments || []).filter(segment =>
    segment.text.toLocaleLowerCase('pt-BR').includes(value)
  );
});
const currentSegment = segment =>
  synchronized.value &&
  Number.isFinite(props.currentTime) &&
  props.currentTime >= segment.start &&
  props.currentTime < segment.end;
const seek = segment => {
  if (!synchronized.value || !source.value.segments.includes(segment)) return;
  emit('seek', {
    accountId: String(props.accountId),
    recordingId: String(props.recordingId),
    callId: props.callId,
    audioHash: source.value.audio_sha256,
    seconds: segment.start,
  });
};
const filtered = computed(() => {
  const value = query.value.trim().toLocaleLowerCase('pt-BR');
  return original.value
    .split('\n')
    .filter(line => line.toLocaleLowerCase('pt-BR').includes(value));
});
async function load() {
  generation += 1;
  const own = generation;
  const account = String(props.accountId);
  const recording = String(props.recordingId);
  const call = props.callId;
  source.value = null;
  error.value = '';
  loading.value = true;
  try {
    const { data } = await API.recordingTranscript(account, recording);
    if (own !== generation) return;
    const valid =
      String(data.account_id) === account &&
      String(data.recording_id) === recording &&
      data.call_id === call &&
      (data.text === null || typeof data.text === 'string') &&
      typeof data.source_sha256 === 'string' &&
      /^[0-9a-f]{64}$/.test(data.source_sha256) &&
      validTranscriptTiming(data) &&
      validSegmentSentiments(data);
    if (!valid) throw new Error('transcript_source_identity_mismatch');
    source.value = data;
  } catch (failure) {
    if (own !== generation) return;
    const status = failure.response?.status;
    if ([401, 403, 404].includes(status)) error.value = 'DENIED';
    else if (
      status === 422 &&
      failure.response?.data?.error === 'quality_analysis_not_available'
    )
      error.value = 'NO_ANALYSIS';
    else if (
      status === 503 ||
      failure.response?.data?.error === 'quality_analysis_source_unavailable'
    )
      error.value = 'UNAVAILABLE';
    else error.value = 'ERROR';
  } finally {
    if (own === generation) loading.value = false;
  }
}
watch(
  () => [props.accountId, props.recordingId, props.callId],
  () => {
    query.value = '';
    load();
  },
  { immediate: true, flush: 'pre' }
);
onBeforeUnmount(() => {
  generation += 1;
});
const inDesk = useControlDeskView();
</script>

<template>
  <section
    class="min-w-0 space-y-3 rounded-lg border border-n-violet-6 p-3 text-n-slate-12"
    data-recording-transcript
  >
    <h3 class="font-semibold">{{ labels.TITLE }}</h3>
    <p v-if="loading" role="status">{{ labels.LOADING }}</p>
    <div v-else-if="error" class="space-y-2">
      <p
        :role="error === 'NO_ANALYSIS' ? 'status' : 'alert'"
        :class="error === 'NO_ANALYSIS' ? 'text-n-slate-11' : 'text-n-ruby-11'"
        :data-analysis-state="error"
      >
        {{ labels[error] }}
      </p>
      <button
        type="button"
        class="rounded-lg border border-n-weak px-3 py-2"
        data-transcript-retry
        @click="load"
      >
        {{ labels.RETRY }}
      </button>
    </div>
    <template v-else-if="source">
      <p class="text-xs text-n-slate-11">{{ labels.ORIGINAL }}</p>
      <p
        v-if="!timed"
        class="rounded-lg bg-n-alpha-1 p-3 text-n-slate-11"
        data-transcript-timing-limit
      >
        {{
          source.temporal_alignment === 'not_available_within_source_limit'
            ? t('JRC_CONTACT_CENTER_TRANSCRIPT.SIZE_LIMIT')
            : labels.NO_TIMESTAMPS
        }}
      </p>
      <template v-else>
        <p class="text-n-slate-11" data-transcript-timed>
          {{ t('JRC_CONTACT_CENTER_TRANSCRIPT.TIMED') }}
        </p>
        <p v-if="!synchronized" role="status" data-transcript-audio-binding>
          {{ audioBindingLabel }}
        </p>
      </template>
      <p v-if="!original.trim()" data-transcript-empty>{{ labels.EMPTY }}</p>
      <div
        v-else
        :class="
          inDesk && timed && segments.length
            ? 'grid min-w-0 gap-3 lg:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]'
            : 'contents'
        "
      >
        <label class="block min-w-0" :class="inDesk && 'col-span-full'">
          <span class="mb-1 block text-xs text-n-slate-11">{{
            labels.SEARCH
          }}</span>
          <input
            v-model="query"
            type="search"
            maxlength="100"
            class="w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2 text-n-slate-12"
            data-transcript-search
          />
        </label>
        <section
          v-if="timed && segments.length"
          class="my-3 min-w-0 space-y-2 rounded-lg border border-n-weak p-3"
          :class="
            inDesk &&
            '!my-0 bg-violet-50/60 shadow-sm dark:bg-violet-950/40 lg:col-start-2 lg:row-start-2'
          "
          data-transcript-timeline
        >
          <h4 class="font-medium">
            {{ t('JRC_CONTACT_CENTER_TRANSCRIPT.TIMELINE') }}
          </h4>
          <p class="text-xs text-n-slate-11" data-transcript-timeline-limit>
            {{
              estimates.size
                ? t('JRC_CONTACT_CENTER_TRANSCRIPT.ESTIMATE_LIMIT')
                : t('JRC_CONTACT_CENTER_TRANSCRIPT.TIMELINE_LIMIT')
            }}
          </p>
          <svg
            viewBox="0 0 1000 64"
            role="group"
            :aria-label="t('JRC_CONTACT_CENTER_TRANSCRIPT.TIMELINE')"
            class="h-16 w-full overflow-visible rounded-lg bg-n-solid-2"
          >
            <line x1="0" x2="1000" y1="32" y2="32" class="stroke-n-slate-7" />
            <g
              v-for="segment in segments"
              :key="segment.id"
              role="button"
              :tabindex="synchronized ? 0 : -1"
              :aria-disabled="!synchronized"
              :aria-pressed="currentSegment(segment)"
              :aria-label="
                t('JRC_CONTACT_CENTER_TRANSCRIPT.TIMELINE_POINT', {
                  start: transcriptTimeLabel(segment.start),
                  end: transcriptTimeLabel(segment.end),
                  text: segment.text,
                }) +
                ' ' +
                sentimentLabel(segment)
              "
              class="outline-n-violet-9"
              :class="synchronized ? 'cursor-pointer' : 'opacity-50'"
              :data-transcript-timeline-point="segment.id"
              :data-segment-sentiment="estimates.get(segment.id)?.sentiment"
              :data-segment-confidence="estimates.get(segment.id)?.confidence"
              @click="seek(segment)"
              @keydown.enter.prevent="seek(segment)"
              @keydown.space.prevent="seek(segment)"
            >
              <title>{{ `${segment.text} ${sentimentLabel(segment)}` }}</title>
              <rect
                :x="(1000 * segment.start) / source.duration_seconds"
                :width="
                  Math.max(
                    1,
                    (1000 * (segment.end - segment.start)) /
                      source.duration_seconds
                  )
                "
                y="16"
                height="32"
                rx="6"
                class="stroke-n-violet-11"
                :class="[
                  pointFill(segment),
                  currentSegment(segment) ? 'stroke-4' : 'stroke-1',
                ]"
              />
            </g>
          </svg>
          <div
            class="flex justify-between text-xs tabular-nums text-n-slate-11"
          >
            <span>{{ transcriptTimeLabel(0) }}</span>
            <span>{{ transcriptTimeLabel(source.duration_seconds) }}</span>
          </div>
        </section>
        <div
          class="max-h-72 min-w-0 overflow-y-auto rounded-lg border border-n-weak p-3"
          :class="
            inDesk && 'bg-n-solid-2 shadow-sm lg:col-start-1 lg:row-start-2'
          "
          data-transcript-text
        >
          <template v-if="timed">
            <p v-if="!segments.length" data-transcript-no-matches>
              {{ labels.NO_MATCHES }}
            </p>
            <button
              v-for="segment in segments"
              :key="segment.id"
              type="button"
              :disabled="!synchronized"
              :aria-current="currentSegment(segment) ? 'true' : undefined"
              :aria-label="
                t('JRC_CONTACT_CENTER_TRANSCRIPT.SEEK', {
                  time: transcriptTimeLabel(segment.start),
                })
              "
              :class="
                currentSegment(segment)
                  ? 'border-n-violet-8 bg-n-alpha-2'
                  : 'border-transparent'
              "
              class="mb-2 block w-full rounded-lg border p-2 text-left disabled:cursor-default"
              data-transcript-segment
              @click="seek(segment)"
            >
              <span class="mr-2 font-mono text-xs text-n-violet-11">
                {{
                  `${transcriptTimeLabel(segment.start)} – ${transcriptTimeLabel(segment.end)}`
                }}
              </span>
              <span v-if="segment.speaker" class="text-xs text-n-slate-11">
                {{
                  t('JRC_CONTACT_CENTER_TRANSCRIPT.SPEAKER', {
                    speaker: segment.speaker,
                  })
                }}
              </span>
              <span class="block whitespace-pre-wrap break-words">{{
                segment.text
              }}</span>
              <span
                v-if="estimates.has(segment.id)"
                class="block text-xs text-n-slate-11"
                data-segment-estimate
              >
                {{ sentimentLabel(segment) }}
              </span>
              <span v-if="currentSegment(segment)" class="sr-only">
                {{ t('JRC_CONTACT_CENTER_TRANSCRIPT.CURRENT') }}
              </span>
            </button>
          </template>
          <p
            v-else-if="!query.trim()"
            class="m-0 whitespace-pre-wrap break-words"
          >
            {{ original }}
          </p>
          <template v-else>
            <p v-if="!filtered.length" data-transcript-no-matches>
              {{ labels.NO_MATCHES }}
            </p>
            <p
              v-for="(line, index) in filtered"
              :key="index"
              class="whitespace-pre-wrap break-words"
              data-transcript-block
            >
              {{ line }}
            </p>
          </template>
        </div>
        <details
          v-if="timed"
          class="rounded-lg border border-n-weak p-3"
          :class="inDesk && 'col-span-full'"
        >
          <summary class="cursor-pointer text-n-slate-11">
            {{ t('JRC_CONTACT_CENTER_TRANSCRIPT.FULL_ORIGINAL') }}
          </summary>
          <p
            class="mt-3 whitespace-pre-wrap break-words"
            data-transcript-original
          >
            {{ original }}
          </p>
        </details>
      </div>
      <p class="break-all text-xs text-n-slate-11" data-transcript-source>
        {{ `${labels.SOURCE}: ${source.source_sha256}` }}
      </p>
    </template>
  </section>
</template>
