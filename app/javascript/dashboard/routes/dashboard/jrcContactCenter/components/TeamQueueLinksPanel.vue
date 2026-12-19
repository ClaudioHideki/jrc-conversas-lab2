<script setup>
import { useControlDeskView } from '../controlDeskView';
import { computed, onMounted, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { teamRosterReviewAuthority } from '../composables/useTeamRosterWithdrawalReview';
import { useTeamQueueLinks } from '../composables/useTeamQueueLinks';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  teamId: { type: String, required: true },
});
const emit = defineEmits(['changed', 'denied', 'busy']);
const { t } = useI18n();
const labels = computed(() => ({
  LIMITS: t('JRC_CONTACT_CENTER_TEAMS.LIMITS'),
  LOAD_ERROR: t('JRC_CONTACT_CENTER_TEAMS.LOAD_ERROR'),
  SAVE_ERROR: t('JRC_CONTACT_CENTER_TEAMS.SAVE_ERROR'),
  UNCERTAIN: t('JRC_CONTACT_CENTER_TEAMS.UNCERTAIN'),
  CONFLICT: t('JRC_CONTACT_CENTER_TEAMS.CONFLICT'),
  INELIGIBLE: t('JRC_CONTACT_CENTER_TEAMS.INELIGIBLE'),
  RELOAD: t('JRC_CONTACT_CENTER_TEAMS.RELOAD'),
  DRAFT: t('JRC_CONTACT_CENTER_TEAMS.DRAFT'),
  EMPTY: t('JRC_CONTACT_CENTER_TEAMS.EMPTY'),
  CURRENT: t('JRC_CONTACT_CENTER_TEAMS.CURRENT'),
  USE_CURRENT: t('JRC_CONTACT_CENTER_TEAMS.USE_CURRENT'),
  SEARCH: t('JRC_CONTACT_CENTER_TEAMS.SEARCH'),
  NO_RESULTS: t('JRC_CONTACT_CENTER_TEAMS.NO_RESULTS'),
  LIMIT: t('JRC_CONTACT_CENTER_TEAMS.LIMIT'),
  PAGINATION: t('JRC_CONTACT_CENTER_TEAMS.PAGINATION'),
  REVIEW: t('JRC_CONTACT_CENTER_TEAMS.REVIEW'),
  SAVE: t('JRC_CONTACT_CENTER_TEAMS.SAVE'),
  SAVED: t('JRC_CONTACT_CENTER_TEAMS.SAVED'),
  'REASONS.inactive_team': t('JRC_CONTACT_CENTER_TEAMS.REASONS.inactive_team'),
  'REASONS.inactive_queue': t(
    'JRC_CONTACT_CENTER_TEAMS.REASONS.inactive_queue'
  ),
  'REASONS.incompatible_scope': t(
    'JRC_CONTACT_CENTER_TEAMS.REASONS.incompatible_scope'
  ),
  'REASONS.foreign_scope': t('JRC_CONTACT_CENTER_TEAMS.REASONS.foreign_scope'),
  'REASONS.unverified': t('JRC_CONTACT_CENTER_TEAMS.REASONS.unverified'),
}));
const label = key => labels.value[key];
const currentUser = useMapGetter('getCurrentUser');
const authority = computed(() =>
  JSON.stringify(teamRosterReviewAuthority(currentUser.value, props.accountId))
);
const {
  current,
  selected,
  known,
  candidates,
  query,
  meta,
  loading,
  listing,
  saving,
  error,
  listError,
  mustReload,
  saved,
  reviewed,
  canSave,
  load,
  loadCandidates,
  review,
  useCurrent,
  save,
} = useTeamQueueLinks({
  accountId: computed(() => props.accountId),
  teamId: computed(() => props.teamId),
  authority,
  onDenied: () => emit('denied'),
  onSaved: () => emit('changed'),
});
const nameFor = id => known.value[id]?.name || id;
const remove = id => {
  if (!saving.value)
    selected.value = selected.value.filter(value => value !== id);
};
watch(saving, value => emit('busy', value), { flush: 'sync' });
onMounted(() => load());
const inDesk = useControlDeskView();
</script>

<template>
  <section
    class="min-w-0 space-y-4 text-n-slate-12"
    :class="
      inDesk &&
      'rounded-2xl border border-blue-200 bg-gradient-to-br from-white to-[#f1f6ff] p-4 shadow-[0_3px_8px_#174fc51f] dark:border-blue-800 dark:from-slate-900 dark:to-blue-950'
    "
    data-team-queue-links-panel
  >
    <p class="text-sm text-n-slate-11">{{ label('LIMITS') }}</p>
    <p v-if="loading" role="status">
      {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
    </p>
    <p v-if="error" role="alert" class="text-n-ruby-11">
      {{ label(error) }}
    </p>
    <button
      v-if="mustReload || (!current && !loading)"
      type="button"
      :disabled="loading || saving"
      class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
      data-team-queues-reload
      @click="load({ preserveDraft: Boolean(current) })"
    >
      {{ label('RELOAD') }}
    </button>
    <template v-if="current">
      <section class="space-y-2 rounded-lg border border-n-weak p-3">
        <h4 class="text-sm font-semibold">{{ label('DRAFT') }}</h4>
        <p v-if="!selected.length" class="text-sm text-n-slate-11">
          {{ label('EMPTY') }}
        </p>
        <ul class="space-y-2">
          <li
            v-for="id in selected"
            :key="id"
            class="flex min-w-0 items-start justify-between gap-3"
            :data-team-queue-selected="id"
          >
            <div class="min-w-0 break-words text-sm">
              {{ nameFor(id) }}
              <p v-if="known[id]?.unit_name" class="text-n-slate-11">
                {{ known[id].unit_name }}
              </p>
              <p v-if="known[id]?.reason" class="text-n-amber-11">
                {{ label(`REASONS.${known[id].reason}`) }}
              </p>
            </div>
            <button
              type="button"
              :disabled="saving"
              :aria-label="
                t('JRC_CONTACT_CENTER_TEAMS.REMOVE', { name: nameFor(id) })
              "
              class="shrink-0 text-sm text-n-blue-11"
              :data-team-queue-remove="id"
              @click="remove(id)"
            >
              {{ t('JRC_CONTACT_CENTER.TEAM_SUPERVISION.REMOVE') }}
            </button>
          </li>
        </ul>
      </section>
      <details
        class="rounded-lg border border-n-weak p-3 text-sm"
        data-team-queues-current
      >
        <summary>{{ label('CURRENT') }}</summary>
        <ul class="mt-2 space-y-1">
          <li
            v-for="queue in current.queues"
            :key="queue.id"
            class="break-words"
          >
            {{ queue.name }}
          </li>
        </ul>
        <p v-if="!current.queues.length">{{ label('EMPTY') }}</p>
        <button
          type="button"
          :disabled="saving"
          class="mt-2 text-n-blue-11"
          data-team-queues-use-current
          @click="useCurrent"
        >
          {{ label('USE_CURRENT') }}
        </button>
      </details>
      <div class="flex min-w-0 items-end gap-3">
        <label class="min-w-0 flex-1 text-sm">
          {{ label('SEARCH') }}
          <input
            v-model="query"
            :disabled="saving"
            class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
            data-team-queues-query
            @keydown.enter.prevent="loadCandidates(1)"
          />
        </label>
        <button
          type="button"
          :disabled="saving || listing"
          class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
          data-team-queues-search
          @click="loadCandidates(1)"
        >
          {{ t('JRC_CONTACT_CENTER.ADMIN.SEARCH') }}
        </button>
      </div>
      <p v-if="listError" role="alert" class="text-sm text-n-ruby-11">
        {{ label('LOAD_ERROR') }}
      </p>
      <ul class="space-y-2">
        <li
          v-for="queue in candidates"
          :key="queue.id"
          class="rounded-lg border border-n-weak p-3"
        >
          <label class="flex min-w-0 items-start gap-3 text-sm">
            <input
              v-model="selected"
              type="checkbox"
              :value="queue.id"
              :disabled="
                saving ||
                (!selected.includes(queue.id) &&
                  (!queue.eligible || selected.length >= 128))
              "
              :aria-label="
                t('JRC_CONTACT_CENTER_TEAMS.SELECT', { name: queue.name })
              "
              :data-team-queue-candidate="queue.id"
              class="mt-1 shrink-0"
            />
            <span class="min-w-0 break-words">
              <span class="font-medium">{{ queue.name }}</span>
              <span class="block text-n-slate-11">{{ queue.unit_name }}</span>
              <span v-if="queue.reason" class="block text-n-amber-11">
                {{ label(`REASONS.${queue.reason}`) }}
              </span>
            </span>
          </label>
        </li>
      </ul>
      <p
        v-if="!listing && !listError && !candidates.length"
        class="text-sm text-n-slate-11"
      >
        {{ label('NO_RESULTS') }}
      </p>
      <p
        v-if="selected.length >= 128"
        role="status"
        class="text-sm text-n-amber-11"
      >
        {{ label('LIMIT') }}
      </p>
      <nav
        class="flex flex-wrap items-center gap-3 text-sm"
        :aria-label="label('PAGINATION')"
      >
        <span>{{ t('JRC_CONTACT_CENTER_TEAMS.PAGE', meta) }}</span>
        <button
          type="button"
          :disabled="saving || listing || meta.page <= 1"
          class="rounded-lg border border-n-weak px-3 py-2"
          data-team-queues-previous
          @click="loadCandidates(meta.page - 1)"
        >
          {{ t('JRC_CONTACT_CENTER.ACCESS.PREVIOUS') }}
        </button>
        <button
          type="button"
          :disabled="saving || listing || meta.page >= meta.pages"
          class="rounded-lg border border-n-weak px-3 py-2"
          data-team-queues-next
          @click="loadCandidates(meta.page + 1)"
        >
          {{ t('JRC_CONTACT_CENTER.ACCESS.NEXT') }}
        </button>
      </nav>
      <label
        class="flex items-start gap-2 rounded-lg border border-n-weak p-3 text-sm"
      >
        <input
          type="checkbox"
          :checked="reviewed"
          :disabled="saving || loading || listing || mustReload"
          data-team-queues-review
          @change="review($event.target.checked)"
        />
        <span>{{ label('REVIEW') }}</span>
      </label>
      <button
        type="button"
        :disabled="!canSave"
        class="rounded-lg bg-n-brand px-3 py-2 text-sm text-white disabled:opacity-40"
        data-team-queues-save
        @click="save"
      >
        {{ label('SAVE') }}
      </button>
      <p v-if="saved" role="status" class="text-sm text-n-teal-11">
        {{ label('SAVED') }}
      </p>
    </template>
  </section>
</template>
