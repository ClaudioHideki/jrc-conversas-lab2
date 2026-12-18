<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import ContactCenterAPI from 'dashboard/api/jrcContactCenter';
import RecordingSentimentFactors from './RecordingSentimentFactors.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  recordingId: { type: [String, Number], required: true },
  contextOnly: { type: Boolean, default: false },
});
const { t } = useI18n();
const labels = computed(() => ({
  NO_ANALYSIS: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.NO_ANALYSIS'),
  PROCESSING: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.PROCESSING'),
  PROCESSING_FAILED: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.PROCESSING_FAILED'),
  COMPLETED_WITHOUT_RESULT: t(
    'JRC_CONTACT_CENTER.QUALITY_REVIEW.COMPLETED_WITHOUT_RESULT'
  ),
  PROCESSING_NOT_REPORTED: t(
    'JRC_CONTACT_CENTER.QUALITY_REVIEW.PROCESSING_NOT_REPORTED'
  ),
  UNKNOWN: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.UNKNOWN'),
  IMMUTABLE_ORIGINAL: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.IMMUTABLE_ORIGINAL'),
  LOADING: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.LOADING'),
  DENIED: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.DENIED'),
  SOURCE_UNAVAILABLE: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.SOURCE_UNAVAILABLE'),
  ERROR: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.ERROR'),
  RETRY: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.RETRY'),
  ORIGINAL_CLASS: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.ORIGINAL_CLASS'),
  ORIGINAL_QUALITY: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.ORIGINAL_QUALITY'),
  SENTIMENT_CONFIDENCE: t(
    'JRC_CONTACT_CENTER.QUALITY_REVIEW.SENTIMENT_CONFIDENCE'
  ),
  ANALYSIS_CONFIDENCE: t(
    'JRC_CONTACT_CENTER.QUALITY_REVIEW.ANALYSIS_CONFIDENCE'
  ),
  CONFIDENCE_LOW: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.CONFIDENCE_LOW'),
  CONFIDENCE_MEDIUM: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.CONFIDENCE_MEDIUM'),
  CONFIDENCE_HIGH: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.CONFIDENCE_HIGH'),
  LOW_CONFIDENCE_NOTE: t(
    'JRC_CONTACT_CENTER.QUALITY_REVIEW.LOW_CONFIDENCE_NOTE'
  ),
  MODEL: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.MODEL'),
  SOURCE_ID: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.SOURCE_ID'),
  SOURCE_STATE: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.SOURCE_STATE'),
  SOURCE_VERSION: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.SOURCE_VERSION'),
  ORIGINAL_SUMMARY: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.ORIGINAL_SUMMARY'),
  ORIGINAL_THEMES: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.ORIGINAL_THEMES'),
  RECOMMENDATIONS: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.RECOMMENDATIONS'),
  SUGGESTIONS_ONLY: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.SUGGESTIONS_ONLY'),
  NO_RECOMMENDATIONS: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.NO_RECOMMENDATIONS'),
  HUMAN_ORIGIN: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.HUMAN_ORIGIN'),
  OLDER_SOURCE_REVIEW: t(
    'JRC_CONTACT_CENTER.QUALITY_REVIEW.OLDER_SOURCE_REVIEW'
  ),
  REVISION: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.REVISION'),
  SUPERVISION_ALERT: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.SUPERVISION_ALERT'),
  SUPERVISION_PRESENT: t(
    'JRC_CONTACT_CENTER.QUALITY_REVIEW.SUPERVISION_PRESENT'
  ),
  SUPERVISION_ABSENT: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.SUPERVISION_ABSENT'),
  SUPERVISION_NOTE: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.SUPERVISION_NOTE'),
  SUPERVISION_REASON: t('JRC_CONTACT_CENTER.QUALITY_REVIEW.SUPERVISION_REASON'),
}));
const text = key => labels.value[key];
const source = ref(null);
const loading = ref(false);
const error = ref('');
const processingState = ref(null);
const processingLabels = {
  processando: 'PROCESSING',
  erro: 'PROCESSING_FAILED',
  concluido: 'COMPLETED_WITHOUT_RESULT',
  not_reported: 'PROCESSING_NOT_REPORTED',
};
let generation = 0;
const original = computed(() => source.value?.original || {});
const contextSummary = computed(() => {
  const value = original.value.resumo_conversa;
  return typeof value === 'string' && value.trim() ? value : text('UNKNOWN');
});
const contextThemes = computed(() =>
  Array.isArray(original.value.themes)
    ? original.value.themes.filter(
        value => typeof value === 'string' && value.trim()
      )
    : []
);
const sourceState = computed(() => {
  const value = original.value.status;
  return typeof value === 'string' && value.trim() ? value : text('UNKNOWN');
});
const sourceVersion = computed(() => {
  const value = source.value?.source_sha256;
  return typeof value === 'string' && /^[0-9a-f]{64}$/.test(value)
    ? value
    : text('UNKNOWN');
});
const confidenceLabel = computed(() => {
  switch (original.value.analysis_confidence) {
    case 'baixa':
      return 'CONFIDENCE_LOW';
    case 'media':
      return 'CONFIDENCE_MEDIUM';
    case 'alta':
      return 'CONFIDENCE_HIGH';
    default:
      return 'UNKNOWN';
  }
});
const supervisionSignal = computed(() => {
  const value = original.value.alerta_supervisao;
  return typeof value === 'boolean' ? value : null;
});
const supervisionLabel = computed(() => {
  if (supervisionSignal.value === true) return 'SUPERVISION_PRESENT';
  if (supervisionSignal.value === false) return 'SUPERVISION_ABSENT';
  return 'UNKNOWN';
});
const supervisionReason = computed(() => {
  const value = original.value.motivo_alerta;
  return typeof value === 'string' && value.trim() ? value : null;
});
const shown = value =>
  value === null || value === undefined || value === ''
    ? text('UNKNOWN')
    : value;
const sameOrigin = data =>
  String(data.account_id) === String(props.accountId) &&
  String(data.recording_id) === String(props.recordingId);

async function load() {
  generation += 1;
  const own = generation;
  source.value = null;
  processingState.value = null;
  loading.value = true;
  error.value = '';
  try {
    const { data } = await ContactCenterAPI.qualityReview(
      props.accountId,
      props.recordingId
    );
    if (own !== generation) return;
    if (!sameOrigin(data)) throw new Error('quality_source_identity_mismatch');
    source.value = data;
  } catch (failure) {
    if (own !== generation) return;
    const status = failure.response?.status;
    if ([401, 403, 404].includes(status)) error.value = 'DENIED';
    else if (
      status === 422 &&
      failure.response?.data?.error === 'quality_analysis_not_available'
    ) {
      error.value = 'NO_ANALYSIS';
      const data = failure.response.data;
      if (
        sameOrigin(data) &&
        typeof data.processing_state === 'string' &&
        Object.hasOwn(processingLabels, data.processing_state)
      )
        processingState.value = data.processing_state;
    } else if (status === 503) error.value = 'SOURCE_UNAVAILABLE';
    else error.value = 'ERROR';
  } finally {
    if (own === generation) loading.value = false;
  }
}
watch([() => props.accountId, () => props.recordingId], load, {
  flush: 'sync',
});
onMounted(load);
onBeforeUnmount(() => {
  generation += 1;
  source.value = null;
  processingState.value = null;
});
</script>

<template>
  <section
    class="min-w-0 space-y-4 rounded-lg border border-n-violet-6 bg-n-solid-1 p-4 text-n-slate-12"
    data-recording-original-analysis
  >
    <p
      v-if="!contextOnly"
      class="text-sm text-n-slate-11"
      data-original-review-scope-note
    >
      {{ text('IMMUTABLE_ORIGINAL') }}
    </p>
    <p v-if="loading" role="status">{{ text('LOADING') }}</p>
    <div v-else-if="error" class="space-y-3">
      <p
        :role="error === 'NO_ANALYSIS' ? 'status' : 'alert'"
        class="break-words"
        :class="error === 'NO_ANALYSIS' ? 'text-n-slate-11' : 'text-n-ruby-11'"
        :data-analysis-state="error"
      >
        {{ text(error) }}
      </p>
      <p
        v-if="processingState"
        :role="processingState === 'erro' ? 'alert' : 'status'"
        class="break-words"
        :class="
          processingState === 'erro' ? 'text-n-ruby-11' : 'text-n-slate-11'
        "
        :data-analysis-processing-state="processingState"
      >
        {{ text(processingLabels[processingState]) }}
      </p>
      <button
        type="button"
        class="rounded-lg border border-n-violet-6 px-3 py-2 text-n-violet-11"
        data-recording-analysis-retry
        @click="load"
      >
        {{ text('RETRY') }}
      </button>
    </div>
    <div
      v-else-if="source && contextOnly"
      class="grid min-w-0 gap-4 lg:grid-cols-2"
      data-recording-context-analysis
    >
      <section
        class="min-w-0 space-y-2 rounded-lg border border-n-violet-6 bg-n-violet-2 p-3"
      >
        <h3 class="font-semibold text-n-violet-11">
          {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.NICO_SUMMARY') }}
        </h3>
        <p
          class="whitespace-pre-wrap break-words"
          data-context-native-analysis-summary
        >
          {{ contextSummary }}
        </p>
        <p class="text-xs text-n-slate-11">
          {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.NICO_SUMMARY_ORIGIN') }}
        </p>
      </section>
      <section class="min-w-0 space-y-2 rounded-lg border border-n-weak p-3">
        <RecordingSentimentFactors :value="original.sentiment_factors" />
        <template v-if="contextThemes.length">
          <h4 class="text-sm font-medium text-n-slate-11">
            {{ text('ORIGINAL_THEMES') }}
          </h4>
          <ul
            class="list-inside list-disc break-words"
            data-context-native-analysis-themes
          >
            <li v-for="(theme, index) in contextThemes" :key="index">
              {{ theme }}
            </li>
          </ul>
        </template>
      </section>
    </div>
    <template v-else-if="source">
      <dl class="grid min-w-0 grid-cols-1 gap-3 sm:grid-cols-2">
        <div>
          <dt class="text-xs text-n-slate-11">{{ text('ORIGINAL_CLASS') }}</dt>
          <dd data-analysis-original-sentiment>
            {{ shown(original.sentimento_cliente) }}
          </dd>
        </div>
        <div>
          <dt class="text-xs text-n-slate-11">
            {{ text('ORIGINAL_QUALITY') }}
          </dt>
          <dd data-analysis-original-score>{{ shown(original.nota_final) }}</dd>
        </div>
        <div>
          <dt class="text-xs text-n-slate-11">
            {{ text('SENTIMENT_CONFIDENCE') }}
          </dt>
          <dd>{{ shown(original.sentiment_confidence) }}</dd>
        </div>
        <div>
          <dt class="text-xs text-n-slate-11">
            {{ text('ANALYSIS_CONFIDENCE') }}
          </dt>
          <dd data-analysis-confidence>{{ text(confidenceLabel) }}</dd>
        </div>
        <div>
          <dt class="text-xs text-n-slate-11">{{ text('MODEL') }}</dt>
          <dd class="break-all">{{ shown(original.model) }}</dd>
        </div>
        <div>
          <dt class="text-xs text-n-slate-11">{{ text('SOURCE_ID') }}</dt>
          <dd class="break-all" data-analysis-source-id>
            {{ shown(original.id) }}
          </dd>
        </div>
        <div>
          <dt class="text-xs text-n-slate-11">{{ text('SOURCE_STATE') }}</dt>
          <dd class="break-words" data-analysis-source-state>
            {{ sourceState }}
          </dd>
        </div>
        <div class="sm:col-span-2">
          <dt class="text-xs text-n-slate-11">{{ text('SOURCE_VERSION') }}</dt>
          <dd class="break-all text-xs" data-analysis-source-version>
            {{ sourceVersion }}
          </dd>
        </div>
      </dl>
      <p
        v-if="original.analysis_confidence === 'baixa'"
        role="status"
        class="rounded-lg border border-n-amber-6 bg-n-amber-2 p-3 text-sm text-n-amber-12"
        data-analysis-low-confidence
      >
        {{ text('LOW_CONFIDENCE_NOTE') }}
      </p>
      <section
        class="min-w-0 space-y-2 rounded-lg border p-3"
        :class="
          supervisionSignal === true
            ? 'border-n-ruby-6 bg-n-ruby-2'
            : 'border-n-weak bg-n-solid-2'
        "
        data-analysis-supervision-signal
      >
        <h3 class="font-semibold">{{ text('SUPERVISION_ALERT') }}</h3>
        <p data-analysis-supervision-state>{{ text(supervisionLabel) }}</p>
        <p class="text-xs text-n-slate-11">{{ text('SUPERVISION_NOTE') }}</p>
        <div v-if="supervisionReason">
          <h4 class="text-xs text-n-slate-11">
            {{ text('SUPERVISION_REASON') }}
          </h4>
          <p
            class="whitespace-pre-wrap break-words"
            data-analysis-supervision-reason
          >
            {{ supervisionReason }}
          </p>
        </div>
      </section>
      <div>
        <h3 class="font-semibold text-n-violet-11">
          {{ text('ORIGINAL_SUMMARY') }}
        </h3>
        <p
          class="whitespace-pre-wrap break-words"
          data-analysis-original-summary
        >
          {{ shown(original.resumo_conversa) }}
        </p>
      </div>
      <div>
        <h3 class="font-semibold text-n-violet-11">
          {{ text('ORIGINAL_THEMES') }}
        </h3>
        <ul
          v-if="original.themes?.length"
          class="list-inside list-disc break-words"
        >
          <li v-for="(theme, index) in original.themes" :key="index">
            {{ theme }}
          </li>
        </ul>
        <p v-else class="text-n-slate-11">{{ text('UNKNOWN') }}</p>
      </div>
      <RecordingSentimentFactors :value="original.sentiment_factors" />
      <div>
        <h3 class="font-semibold text-n-violet-11">
          {{ text('RECOMMENDATIONS') }}
        </h3>
        <p class="text-xs text-n-slate-11">{{ text('SUGGESTIONS_ONLY') }}</p>
        <ul
          v-if="original.recommendations?.length"
          class="list-inside list-disc break-words"
        >
          <li v-for="row in original.recommendations" :key="row.id">
            {{ row.text }}
          </li>
        </ul>
        <p v-else class="text-n-slate-11">{{ text('NO_RECOMMENDATIONS') }}</p>
      </div>
      <div
        v-if="source.latest_review"
        class="space-y-2 rounded-lg border border-n-blue-6 p-3"
        data-analysis-latest-human
      >
        <h3 class="font-semibold text-n-blue-11">{{ text('HUMAN_ORIGIN') }}</h3>
        <p
          v-if="source.latest_review.source_sha256 !== source.source_sha256"
          class="text-xs text-n-amber-11"
          data-analysis-older-human-source
        >
          {{ text('OLDER_SOURCE_REVIEW') }}
        </p>
        <p class="break-words">
          {{ source.latest_review.values.adjusted_summary }}
        </p>
        <p class="text-xs text-n-slate-11">
          {{ text('REVISION') }} {{ source.latest_review.revision }}
        </p>
      </div>
    </template>
  </section>
</template>
