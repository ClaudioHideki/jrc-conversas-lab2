<script setup>
import { computed, getCurrentInstance } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAudioQueueBindings } from '../composables/useAudioQueueBindings';
import AudioVersionPreview from './AudioVersionPreview.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  assetId: { type: String, required: true },
  unitId: { type: String, required: true },
  canManage: { type: Boolean, required: true },
  contextKey: { type: String, default: '' },
});
const emit = defineEmits(['denied']);
const { t } = useI18n();
const { uid } = getCurrentInstance();
const labels = computed(() => ({
  TITLE: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.TITLE'),
  TAB: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.TAB'),
  URA_TAB: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.URA_TAB'),
  LIMITS: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.LIMITS'),
  LOADING: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.LOADING'),
  EMPTY: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.EMPTY'),
  SEARCH: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.SEARCH'),
  SEARCH_BUTTON: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.SEARCH_BUTTON'),
  QUEUE: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.QUEUE'),
  SELECT_QUEUE: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.SELECT_QUEUE'),
  VERSION: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.VERSION'),
  SELECT_VERSION: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.SELECT_VERSION'),
  NOT_READY: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.NOT_READY'),
  CURRENT: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.CURRENT'),
  NO_CURRENT: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.NO_CURRENT'),
  REVIEW: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.REVIEW'),
  SAVE: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.SAVE'),
  REMOVE: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.REMOVE'),
  RETRY: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.RETRY'),
  RELOAD: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.RELOAD'),
  SAVED: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.SAVED'),
  PREVIOUS: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.PREVIOUS'),
  NEXT: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.NEXT'),
  OPEN: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.OPEN'),
  AUDIO: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.AUDIO'),
  REVISION: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.REVISION'),
  LOAD_ERROR: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.LOAD_ERROR'),
  CONFLICT: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.CONFLICT'),
  UNKNOWN_RESULT: t('JRC_CONTACT_CENTER_AUDIO_QUEUES.UNKNOWN_RESULT'),
}));
const label = key => labels.value[key];
const {
  links,
  queues,
  versions,
  selectedVersion,
  pages,
  queueSearch,
  queueId,
  versionId,
  target,
  busy,
  error,
  saved,
  intent,
  reviewed,
  canLink,
  canUnlink,
  canRetry,
  loadLinks,
  loadQueues,
  loadVersions,
  chooseQueue,
  review,
  submit,
  reloadTarget,
} = useAudioQueueBindings({
  accountId: computed(() => props.accountId),
  assetId: computed(() => props.assetId),
  unitId: computed(() => props.unitId),
  canManage: computed(() => props.canManage),
  contextKey: computed(() => props.contextKey),
  onDenied: () => emit('denied'),
});
const ids = Object.fromEntries(
  ['search', 'queue', 'version', 'review'].map(key => [
    key,
    'queue-audio-' + uid + '-' + key,
  ])
);
const selectedOutsidePage = computed(
  () =>
    target.value &&
    !queues.value.some(row => String(row.id) === target.value.queue_id)
);
const pageLabel = slot =>
  t('JRC_CONTACT_CENTER_AUDIO_QUEUES.PAGE', {
    page: pages[slot].page,
    pages: Math.max(1, pages[slot].pages),
  });
const referenceLabel = reference =>
  label('AUDIO') +
  ' ' +
  reference.asset_id +
  ' · ' +
  label('REVISION') +
  ' ' +
  reference.version_id;
const versionLabel = row => [row.number, row.file_name].join(' · ');
const currentReferenceLabel = reference =>
  [label('CURRENT'), referenceLabel(reference)].join(': ');
</script>

<template>
  <section
    class="min-w-0 space-y-4 text-sm text-n-slate-12"
    data-audio-queue-bindings
  >
    <h4 class="font-semibold">{{ label('TITLE') }}</h4>
    <p
      class="rounded-lg border border-n-amber-6 bg-n-amber-2 p-3 text-n-amber-11"
    >
      {{ label('LIMITS') }}
    </p>
    <p v-if="busy" role="status">{{ label('LOADING') }}</p>
    <p v-if="saved" role="status" class="text-n-teal-11" data-queue-audio-saved>
      {{ label('SAVED') }}
    </p>
    <div
      v-if="error"
      role="alert"
      class="space-y-2 text-n-ruby-11"
      data-queue-audio-error
    >
      <p>{{ label(error) }}</p>
      <button
        v-if="error !== 'UNKNOWN_RESULT'"
        type="button"
        :disabled="busy"
        class="text-n-blue-11"
        data-queue-audio-reload
        @click="reloadTarget"
      >
        {{ label('RELOAD') }}
      </button>
    </div>
    <p v-if="!links.length && !busy">{{ label('EMPTY') }}</p>
    <article
      v-for="row in links"
      :key="row.queue_id"
      class="min-w-0 space-y-2 rounded-lg border border-n-weak p-3"
      :data-queue-audio-link="row.queue_id"
    >
      <h5 class="break-words font-semibold">{{ row.queue_name }}</h5>
      <p class="break-words">
        {{ referenceLabel(row.binding.audio_reference) }}
      </p>
      <p class="break-all text-xs text-n-slate-11">
        {{ row.binding.audio_reference.sha256 }}
      </p>
      <button
        type="button"
        :disabled="busy || Boolean(intent)"
        class="text-n-blue-11"
        data-queue-audio-open
        @click="chooseQueue(row.queue_id)"
      >
        {{ label('OPEN') }}
      </button>
    </article>
    <nav
      v-if="pages.links.pages > 1"
      class="flex flex-wrap items-center gap-3"
      :aria-label="label('TITLE')"
    >
      <button
        type="button"
        :disabled="busy || pages.links.page <= 1"
        @click="loadLinks(pages.links.page - 1)"
      >
        {{ label('PREVIOUS') }}
      </button>
      <span>{{ pageLabel('links') }}</span>
      <button
        type="button"
        :disabled="busy || pages.links.page >= pages.links.pages"
        @click="loadLinks(pages.links.page + 1)"
      >
        {{ label('NEXT') }}
      </button>
    </nav>
    <fieldset
      :disabled="busy || Boolean(intent) || !canManage"
      class="min-w-0 space-y-3 rounded-lg border border-n-weak p-3 disabled:opacity-60"
    >
      <label :for="ids.search" class="block min-w-0">
        <span>{{ label('SEARCH') }}</span>
        <input
          :id="ids.search"
          v-model="queueSearch"
          type="search"
          maxlength="120"
          data-queue-audio-search
          class="mt-1 w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
        />
      </label>
      <button
        type="button"
        data-queue-audio-search-button
        class="rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11"
        @click="loadQueues(1)"
      >
        {{ label('SEARCH_BUTTON') }}
      </button>
      <label :for="ids.queue" class="block min-w-0">
        <span>{{ label('QUEUE') }}</span>
        <select
          :id="ids.queue"
          :value="queueId"
          data-queue-audio-target
          class="mt-1 w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
          @change="chooseQueue($event.target.value)"
        >
          <option value="">{{ label('SELECT_QUEUE') }}</option>
          <option v-if="selectedOutsidePage" :value="target.queue_id">
            {{ target.queue_name }}
          </option>
          <option v-for="row in queues" :key="row.id" :value="String(row.id)">
            {{ row.name }}
          </option>
        </select>
      </label>
      <nav
        v-if="pages.queues.pages > 1"
        class="flex flex-wrap items-center gap-3"
      >
        <button
          type="button"
          :disabled="pages.queues.page <= 1"
          @click="loadQueues(pages.queues.page - 1)"
        >
          {{ label('PREVIOUS') }}
        </button>
        <span>{{ pageLabel('queues') }}</span>
        <button
          type="button"
          :disabled="pages.queues.page >= pages.queues.pages"
          @click="loadQueues(pages.queues.page + 1)"
        >
          {{ label('NEXT') }}
        </button>
      </nav>
      <label :for="ids.version" class="block min-w-0">
        <span>{{ label('VERSION') }}</span>
        <select
          :id="ids.version"
          v-model="versionId"
          data-queue-audio-version
          class="mt-1 w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
        >
          <option value="">{{ label('SELECT_VERSION') }}</option>
          <option
            v-for="row in versions"
            :key="row.id"
            :value="row.id"
            :disabled="row.technical_verification?.ready !== true"
          >
            {{ versionLabel(row)
            }}{{
              row.technical_verification?.ready === true
                ? ''
                : ' · ' + label('NOT_READY')
            }}
          </option>
        </select>
      </label>
      <nav
        v-if="pages.versions.pages > 1"
        class="flex flex-wrap items-center gap-3"
      >
        <button
          type="button"
          :disabled="pages.versions.page <= 1"
          @click="loadVersions(pages.versions.page - 1)"
        >
          {{ label('PREVIOUS') }}
        </button>
        <span>{{ pageLabel('versions') }}</span>
        <button
          type="button"
          :disabled="pages.versions.page >= pages.versions.pages"
          @click="loadVersions(pages.versions.page + 1)"
        >
          {{ label('NEXT') }}
        </button>
      </nav>
      <AudioVersionPreview
        v-if="selectedVersion?.technical_verification?.ready === true"
        :key="`${accountId}:${contextKey}:${unitId}:${assetId}:${selectedVersion.id}`"
        :account-id="accountId"
        :asset-id="assetId"
        :version="selectedVersion"
        :inspection-id="selectedVersion.technical_verification.id"
        :metadata="selectedVersion.technical_verification.metadata"
        :can-manage="canManage && !intent"
        @denied="emit('denied')"
      />
      <div v-if="target" class="min-w-0 space-y-1 rounded-lg bg-n-solid-2 p-3">
        <p class="break-words font-medium">{{ target.queue_name }}</p>
        <p v-if="target.binding?.status === 'linked'" class="break-words">
          {{ currentReferenceLabel(target.binding.audio_reference) }}
        </p>
        <p v-else>{{ label('NO_CURRENT') }}</p>
      </div>
      <label :for="ids.review" class="flex items-start gap-2">
        <input
          :id="ids.review"
          type="checkbox"
          :checked="reviewed"
          data-queue-audio-review
          @change="review($event.target.checked)"
        />
        <span class="min-w-0 break-words">{{ label('REVIEW') }}</span>
      </label>
    </fieldset>
    <div class="flex min-w-0 flex-wrap gap-2">
      <button
        v-if="!intent"
        type="button"
        :disabled="!canLink"
        data-queue-audio-save
        class="max-w-full rounded-lg bg-n-brand px-3 py-2 text-white disabled:opacity-40"
        @click="submit('linked')"
      >
        {{ label('SAVE') }}
      </button>
      <button
        v-if="!intent"
        type="button"
        :disabled="!canUnlink"
        data-queue-audio-unlink
        class="max-w-full rounded-lg border border-n-weak px-3 py-2 disabled:opacity-40"
        @click="submit('unlinked')"
      >
        {{ label('REMOVE') }}
      </button>
      <button
        v-if="intent"
        type="button"
        :disabled="!canRetry"
        data-queue-audio-retry
        class="max-w-full rounded-lg bg-n-brand px-3 py-2 text-white disabled:opacity-40"
        @click="submit(intent.status)"
      >
        {{ label('RETRY') }}
      </button>
    </div>
  </section>
</template>
