<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useQuickActionContext } from './useQuickActionAccess';
import { FEATURE_FLAGS } from 'dashboard/featureFlags';
import ContactCenterAPI from 'dashboard/api/jrcContactCenter';
import { useSipWebphone } from 'dashboard/routes/dashboard/webphone/useSipWebphone';
import InboxVoicePanel from 'dashboard/routes/dashboard/inbox/InboxVoicePanel.vue';
import { clearVoiceNoteDrafts } from 'dashboard/routes/dashboard/inbox/voiceNoteDrafts';
import { useActiveVoiceContext } from 'dashboard/routes/dashboard/inbox/useActiveVoiceContext';
import { useEmbeddedSoftphone } from 'dashboard/routes/dashboard/webphone/useEmbeddedSoftphone';
import {
  writeVoiceNoteDraft,
  readVoiceNoteDraft,
  deleteVoiceNoteDraft,
} from 'dashboard/routes/dashboard/inbox/voiceNoteDrafts';
import {
  clearOutboundVoiceDrafts,
  getOutboundVoiceDraft,
  setOutboundVoiceDraft,
  deleteOutboundVoiceDraft,
} from 'dashboard/routes/dashboard/inbox/outboundVoiceDrafts';
import OutboundVoiceDialog from './OutboundVoiceDialog.vue';
import VoicePresenceControl from './VoicePresenceControl.vue';
import { voiceShellState } from 'dashboard/routes/dashboard/webphone/voiceShell';

defineOptions({ inheritAttrs: false });
const { t } = useI18n();
const router = useRouter();
const { accountId, userId, routeAllowed, policy } = useQuickActionContext();
const sip = useSipWebphone();
const context = ref(null);
const outboundOpen = ref(false);
const initialPhone = ref('');
const allowed = computed(() => routeAllowed('ramal_index'));
const sameAccount = computed(
  () => Number(sip.accountId.value) === Number(accountId.value)
);
const active = computed(
  () => allowed.value && sameAccount.value && sip.hasCall.value
);
const lookupEnabled = computed(
  () => allowed.value && context.value?.capabilities?.operate === true
);
const identity = computed(() =>
  allowed.value &&
  sameAccount.value &&
  sip.callId.value &&
  sip.callId.value !== '—' &&
  context.value?.provider?.key
    ? {
        accountId: Number(accountId.value),
        provider: context.value.provider.key,
        sessionId: sip.callId.value,
      }
    : null
);
const attendance = useActiveVoiceContext(identity, lookupEnabled);
const statusKey = computed(() => {
  if (!active.value) return 'NO_ACTIVE_CALL';
  if (sip.incoming.value) return 'INCOMING';
  if (sip.held.value) return 'ON_HOLD';
  return sip.established.value ? 'CONNECTED' : 'DIALING';
});
let generation = 0;
let stateTimer;
watch(
  [accountId, userId, allowed],
  async () => {
    generation += 1;
    const version = generation;
    context.value = null;
    voiceShellState.value = null;
    clearTimeout(stateTimer);
    outboundOpen.value = false;
    clearVoiceNoteDrafts();
    clearOutboundVoiceDrafts();
    if (
      !allowed.value ||
      !policy.isFeatureFlagEnabled(FEATURE_FLAGS.JRC_CONTACT_CENTER)
    )
      return;
    try {
      const [result, state] = await Promise.allSettled([
        ContactCenterAPI.context(accountId.value),
        ContactCenterAPI.agentState(accountId.value),
      ]);
      if (version !== generation) return;
      if (
        result.status === 'fulfilled' &&
        Number(result.value.data.account_id) === Number(accountId.value)
      )
        context.value = result.value.data;
      const agent =
        state.status === 'fulfilled' &&
        Number(state.value.data.account_id) === Number(accountId.value)
          ? state.value.data.item
          : null;
      voiceShellState.value = {
        accountId: Number(accountId.value),
        userId: Number(userId.value),
        context: context.value,
        agent,
      };
      const refreshState = async () => {
        const agentBeforeRequest = voiceShellState.value?.agent;
        try {
          const response = (await ContactCenterAPI.agentState(accountId.value))
            .data;
          if (
            version === generation &&
            voiceShellState.value?.agent === agentBeforeRequest &&
            Number(response.account_id) === Number(accountId.value)
          )
            voiceShellState.value = {
              ...voiceShellState.value,
              agent: response.item,
            };
        } catch {
          /* Do not invent a new presence state after a failed read. */
        }
        if (version === generation)
          stateTimer = setTimeout(refreshState, 15000);
      };
      if (context.value?.capabilities?.operate)
        stateTimer = setTimeout(refreshState, 15000);
    } catch {
      /* SIP remains usable; customer and persistence context stay unavailable. */
    }
  },
  { immediate: true }
);
onBeforeUnmount(() => {
  generation += 1;
  clearTimeout(stateTimer);
  voiceShellState.value = null;
  clearVoiceNoteDrafts();
  clearOutboundVoiceDrafts();
});
const qualificationPending = computed(
  () =>
    voiceShellState.value?.agent?.state === 'acw' ||
    Boolean(voiceShellState.value?.agent?.pending_qualifications?.length)
);
const openOutbound = number => {
  if (!allowed.value || !sameAccount.value) {
    useAlert(t('VOICE_V4.DIAL_RESTRICTED'));
    return;
  }
  if (sip.hasCall.value ? Boolean(number) : qualificationPending.value) {
    useAlert(
      t(
        sip.hasCall.value
          ? 'VOICE_V4.CALL_ALREADY_ACTIVE'
          : 'SOFTPHONE.INBOX.QUALIFICATION_PENDING'
      )
    );
    return;
  }
  initialPhone.value = typeof number === 'string' ? number : '';
  outboundOpen.value = true;
};
useEmbeddedSoftphone(accountId, allowed, openOutbound);
watch(attendance, value => {
  if (value?.status !== 'linked' || value.accountId !== Number(accountId.value))
    return;
  const draft = getOutboundVoiceDraft({ ...value, userId: userId.value });
  const pendingNote = readVoiceNoteDraft(
    value.accountId,
    userId.value,
    `sip:${value.sessionId}`
  );
  const currentDraft = readVoiceNoteDraft(
    value.accountId,
    userId.value,
    value.record.id
  );
  if (
    (!draft && !pendingNote?.text) ||
    (currentDraft && currentDraft.text !== currentDraft.baseline)
  )
    return;
  const baseline = value.record.metadata?.attendance_observations?.text || '';
  const text = [
    baseline,
    draft?.reason ? `${t('VOICE_V4.REASON')}: ${draft.reason}` : '',
    draft?.notes,
    pendingNote?.text,
  ]
    .filter(Boolean)
    .join('\n');
  writeVoiceNoteDraft(value.accountId, userId.value, value.record.id, {
    text,
    baseline,
    version: value.record.lock_version,
  });
  deleteOutboundVoiceDraft({ ...value, userId: userId.value });
  deleteVoiceNoteDraft(value.accountId, userId.value, `sip:${value.sessionId}`);
});
const openAttendance = () => {
  if (attendance.value?.status !== 'linked' || !active.value) return;
  router.push({
    name: 'inbox_view_conversation',
    params: {
      accountId: accountId.value,
      type: 'call',
      id: attendance.value.record.id,
    },
  });
};
</script>

<template>
  <section
    v-if="allowed"
    data-global-voice-bar
    :aria-label="t('VOICE_V4.BAR_LABEL')"
    class="shrink-0 border-b border-n-strong px-3 py-1.5 sm:px-4"
    :class="active ? 'bg-n-teal-3' : 'bg-n-solid-1'"
  >
    <div class="flex flex-wrap items-center gap-x-3 gap-y-1">
      <div class="md:hidden">
        <VoicePresenceControl
          :account-id="Number(accountId)"
          :user-id="Number(userId)"
        />
      </div>
      <div
        :class="active ? 'contents' : 'ms-auto flex min-w-0 items-center gap-3'"
      >
        <div
          class="flex min-w-0 items-center gap-2"
          :class="{ 'flex-1 sm:max-w-80 sm:flex-none': active }"
        >
          <span
            class="grid size-8 shrink-0 place-items-center rounded-lg bg-n-teal-3 text-n-teal-11"
          >
            <span class="i-lucide-phone size-4" aria-hidden="true" />
          </span>
          <div class="min-w-0 text-xs">
            <div
              class="flex flex-wrap items-center gap-2 font-semibold"
              role="status"
              data-voice-status
            >
              <span>{{ t(`VOICE_V4.${statusKey}`) }}</span>
              <span
                v-if="active && sip.established.value"
                class="tabular-nums"
                >{{ sip.duration.value }}</span
              >
            </div>
            <div
              v-if="active"
              class="flex flex-wrap gap-x-3 text-xs text-n-slate-11"
            >
              <span>{{
                sip.remoteNumber.value ||
                t('SOFTPHONE.CENTRAL.UNKNOWN_CUSTOMER')
              }}</span>
              <span v-if="attendance?.record?.queue?.name">{{
                attendance.record.queue.name
              }}</span>
              <span v-if="attendance?.record?.protocol">{{
                attendance.record.protocol
              }}</span>
              <button
                v-if="attendance?.status === 'linked'"
                type="button"
                class="underline focus-visible:outline focus-visible:outline-2"
                @click="openAttendance"
              >
                {{ t('VOICE_V4.OPEN_ATTENDANCE') }}
              </button>
            </div>
            <span
              v-if="active && lookupEnabled && attendance?.status !== 'linked'"
              class="text-xs text-n-slate-11"
              >{{ t('VOICE_V4.ATTENDANCE_PENDING') }}</span
            >
          </div>
        </div>
        <button
          type="button"
          data-voice-dialpad
          :title="t(active ? 'VOICE_V4.BAR_LABEL' : 'VOICE_V4.NEW_CALL')"
          :aria-label="t(active ? 'VOICE_V4.BAR_LABEL' : 'VOICE_V4.NEW_CALL')"
          class="inline-flex min-h-9 items-center gap-2 rounded-lg border border-n-blue-6 bg-n-blue-3 px-3 text-xs font-semibold text-n-blue-11 hover:bg-n-blue-4 focus-visible:ring-2 focus-visible:ring-n-brand disabled:opacity-40"
          :class="active ? 'ms-auto' : 'shrink-0'"
          :disabled="!sameAccount || (!active && qualificationPending)"
          @click="openOutbound()"
        >
          <span class="i-lucide-grid-3x3 size-4" aria-hidden="true" />
          {{ t(active ? 'VOICE_V4.BAR_LABEL' : 'SOFTPHONE.CENTRAL.KEYPAD') }}
        </button>
      </div>
      <InboxVoicePanel
        v-if="active && !outboundOpen"
        :account-id="Number(accountId)"
        :allowed="allowed"
        :qualification-pending="qualificationPending"
        session-view
        controls-only
        class="basis-full sm:w-auto sm:basis-auto"
      />
    </div>
    <p
      v-if="sameAccount && !active && sip.errorMessage.value"
      role="alert"
      class="mb-0 mt-1 rounded-lg bg-n-ruby-2 px-3 py-2 text-xs text-n-ruby-11"
    >
      {{ sip.errorMessage.value }}
    </p>
    <OutboundVoiceDialog
      v-if="outboundOpen"
      :account-id="Number(accountId)"
      :user-id="Number(userId)"
      :allowed="allowed"
      :initial-phone="initialPhone"
      :can-lookup="lookupEnabled"
      :can-supervise="context?.capabilities?.supervise === true"
      :qualification-pending="qualificationPending"
      @started="setOutboundVoiceDraft"
      @close="outboundOpen = false"
    />
  </section>
</template>
