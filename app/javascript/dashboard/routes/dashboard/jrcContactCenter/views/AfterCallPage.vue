<script setup>
import { computed, onBeforeUnmount, reactive, ref, watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import API from 'dashboard/api/jrcContactCenter';
import { formatDuration } from 'shared/helpers/timeHelper';
import { useAttendanceClosing } from '../../inbox/useAttendanceClosing';
import PendingQualificationForm from '../../inbox/PendingQualificationForm.vue';
import QualificationDraftReview from '../../inbox/QualificationDraftReview.vue';
import QualificationDraftNavigation from '../../inbox/QualificationDraftNavigation.vue';
import QualificationHistory from '../../inbox/QualificationHistory.vue';
import EndingAttemptHistory from '../../inbox/EndingAttemptHistory.vue';

const route = useRoute();
const router = useRouter();
const { t } = useI18n();
const user = useMapGetter('getCurrentUser');
const accountId = computed(() => route.params.accountId);
const authorityKey = computed(() =>
  JSON.stringify([
    accountId.value,
    user.value?.id,
    user.value?.type,
    accountMembershipAccess(
      user.value?.accounts?.find(
        row => String(row.id) === String(accountId.value)
      )
    ),
  ])
);
const context = ref(null);
const contextLoading = ref(false);
const contextError = ref(false);
const canOperate = computed(
  () => context.value?.capabilities?.operate === true
);
const now = ref(Date.now());
let generation = 0;
const selection = reactive({
  accountId,
  currentCallId: computed(() => route.query.callId || null),
  currentConversationId: computed(() => route.query.conversationId || null),
  ready: canOperate,
});
const isVoice = computed(
  () => Boolean(selection.currentCallId) || !selection.currentConversationId
);
// URL identifiers are selectors only. The existing APIs authorize the current
// actor, attendance and origin on every read/write; no ACW is started here.
const closing = useAttendanceClosing({
  props: selection,
  authorityKey,
  enabled: canOperate,
  supportsClosing: computed(() => true),
  isVoice,
  now,
  showClosing: () => {},
  restoreSelection: record => {
    if (
      closing.draft.dirty.value ||
      closing.draft.conflict.value ||
      closing.saving.value
    )
      return;
    router.replace({
      query: {
        ...route.query,
        callId: record.call_session_id
          ? String(record.call_session_id)
          : undefined,
        conversationId: record.conversation_display_id
          ? String(record.conversation_display_id)
          : undefined,
      },
    });
  },
});
const {
  pending,
  records,
  agent,
  elapsed,
  limit,
  overdue,
  reason,
  result,
  note,
  saving,
  loading,
  error,
} = closing;
const { dirty, conflict, remote, canUseRemote, canReapply, canSave, saved } =
  closing.draft;
const completed = computed(() =>
  records.value.some(record => record.completed_at)
);
const writeError = computed(() => {
  if (closing.writeFailure.value === 'conflicting_acw_rules')
    return t('JRC_CONTACT_CENTER.ACW_OPERATION.DRAFT_RULE_CONFLICT');
  if (closing.writeFailure.value === 'attendance_cycle_conflict')
    return t('JRC_CONTACT_CENTER.ACW_OPERATION.DRAFT_CYCLE_CONFLICT');
  return t('JRC_CONTACT_CENTER.ACW_OPERATION.SAVE_ERROR');
});
const loadContext = async () => {
  generation += 1;
  const current = generation;
  const key = authorityKey.value;
  context.value = null;
  contextError.value = false;
  contextLoading.value = false;
  if (!user.value?.id) return;
  contextLoading.value = true;
  try {
    const { data } = await API.context(accountId.value);
    if (current === generation && key === authorityKey.value)
      context.value = data;
  } catch {
    if (current === generation && key === authorityKey.value)
      contextError.value = true;
  } finally {
    if (current === generation && key === authorityKey.value)
      contextLoading.value = false;
  }
};
watch(authorityKey, loadContext, { immediate: true, flush: 'sync' });
const timer = setInterval(() => {
  now.value = Date.now();
}, 1000);
onBeforeUnmount(() => {
  generation += 1;
  clearInterval(timer);
});
</script>

<template>
  <section
    class="mx-auto w-full min-w-0 max-w-4xl space-y-4 p-4 sm:p-6"
    data-native-after-call
  >
    <h1 class="m-0 text-xl font-semibold text-n-slate-12">
      {{ t('JRC_CONTACT_CENTER.ACW_OPERATION.POLICY_TITLE') }}
    </h1>
    <p v-if="contextLoading" role="status">
      {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
    </p>
    <div v-else-if="contextError" role="alert" class="space-y-2 text-n-ruby-11">
      <p>{{ t('JRC_CONTACT_CENTER.COMMON.ERROR') }}</p>
      <button
        type="button"
        class="rounded border border-n-weak px-3 py-2"
        @click="loadContext"
      >
        {{ t('JRC_CONTACT_CENTER.COMMON.REFRESH') }}
      </button>
    </div>
    <p v-else-if="!canOperate" role="alert" data-after-call-denied>
      {{ t('JRC_CONTACT_CENTER.ADMIN.DENIED') }}
    </p>
    <template v-else>
      <QualificationDraftNavigation
        :dirty="dirty"
        :conflict="conflict"
        :saving="saving"
        :authority-key="authorityKey"
      />
      <RouterLink
        :to="{ name: 'jrc_contact_center_cockpit', params: { accountId } }"
        class="inline-block text-sm text-n-blue-11"
      >
        <span>{{ t('JRC_CONTACT_CENTER.NAV.COCKPIT') }}</span>
      </RouterLink>
      <p class="text-sm text-n-slate-11">
        {{ t('JRC_CONTACT_CENTER.ACW_OPERATION.POLICY_REQUIRED') }}
      </p>
      <div
        v-if="error"
        role="alert"
        class="space-y-2 rounded-lg bg-n-ruby-2 p-3 text-n-ruby-11"
        data-qualification-error
      >
        <p>{{ writeError }}</p>
        <button
          type="button"
          :disabled="saving || loading"
          class="rounded border border-n-weak px-3 py-2 disabled:opacity-50"
          @click="closing.load"
        >
          {{ t('JRC_CONTACT_CENTER.ACW_OPERATION.DRAFT_RELOAD') }}
        </button>
      </div>
      <p v-if="loading || (!agent && !error)" role="status">
        {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
      </p>
      <div
        v-if="pending"
        class="flex min-w-0 flex-wrap items-center gap-3 rounded-lg border border-n-weak bg-n-solid-1 p-3"
        data-qualification-clock
        :data-overdue="overdue"
      >
        <span>{{ t('JRC_CONTACT_CENTER.ACW_OPERATION.DURATION') }}</span>
        <span
          role="timer"
          class="font-semibold tabular-nums"
          data-acw-elapsed
          :data-seconds="elapsed"
          >{{ formatDuration(elapsed) }}</span
        >
        <span data-acw-limit :data-seconds="limit">{{
          t('JRC_CONTACT_CENTER.ACW_OPERATION.APPLIED_LIMIT', {
            time:
              formatDuration(limit) || t('JRC_CONTACT_CENTER.COMMON.UNKNOWN'),
          })
        }}</span>
        <span v-if="overdue" role="status" class="text-n-ruby-11">{{
          t('JRC_CONTACT_CENTER.ACW_OPERATION.OVERDUE')
        }}</span>
      </div>
      <QualificationDraftReview
        v-if="conflict"
        :current="remote"
        :busy="saving || loading"
        :can-use-remote="canUseRemote"
        :can-reapply="canReapply"
        @reload="closing.load"
        @use-remote="closing.draft.useRemote"
        @reapply="closing.draft.reapply"
      />
      <PendingQualificationForm
        v-if="pending || conflict"
        v-model:reason="reason"
        v-model:result="result"
        v-model:note="note"
        :disabled="saving || !pending"
        :conflict="conflict"
        :can-save="canSave"
        :saved="saved && Boolean(pending)"
        :forms-present="closing.forms.present.value"
        :form-reason-codes="closing.forms.reasonCodes.value"
        :reason-options="closing.forms.reasonOptions.value"
        :reason-required="closing.forms.reasonRequired.value"
        :reason-revision="closing.forms.reasonRevision.value"
        :reason-confirmation="closing.confirmation.value"
        :confirmation-scope="closing.confirmationScope.value"
        :can-confirm-reason="closing.canConfirmReason.value"
        :confirmation-busy="saving"
        :confirmation-error="error"
        :selected-form="closing.forms.selected.value"
        :form-values="closing.forms.values.value"
        :form-loading="closing.forms.loading.value"
        :form-error="closing.forms.error.value"
        :form-ready="closing.forms.ready.value"
        @update-form-values="closing.forms.update"
        @reload-form="closing.forms.load"
        @save="closing.saveDraft"
        @confirm-reason="closing.confirmReason"
        @complete="closing.complete"
      />
      <EndingAttemptHistory
        v-if="isVoice && pending"
        :key="`${accountId}:${pending.id}`"
        :account-id="accountId"
        :qualification-id="pending.id"
        :authority-key="authorityKey"
      />
      <p
        v-if="completed && !pending"
        role="status"
        data-qualification-completed
      >
        {{ t('JRC_CONTACT_CENTER.ACW_OPERATION.COMPLETED') }}
      </p>
      <p
        v-else-if="
          !pending &&
          !conflict &&
          agent &&
          !closing.pendingAttendance.value &&
          !loading &&
          !error
        "
        data-after-call-empty
      >
        {{ t('JRC_CONTACT_CENTER.ACW_OPERATION.DRAFT_NO_PENDING') }}
      </p>
      <QualificationHistory
        :records="records"
        :account-id="accountId"
        :authority-key="authorityKey"
      />
    </template>
  </section>
</template>
