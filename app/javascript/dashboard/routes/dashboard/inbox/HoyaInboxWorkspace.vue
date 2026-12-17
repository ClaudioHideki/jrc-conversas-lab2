<script setup>
import {
  computed,
  defineAsyncComponent,
  inject,
  nextTick,
  onBeforeUnmount,
  ref,
  watch,
} from 'vue';
import { useElementSize, useIntersectionObserver } from '@vueuse/core';
import { useI18n } from 'vue-i18n';
import {
  inbox360Labels,
  callStateLabels,
  conversationStateLabels,
} from './inboxPresentation';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import { FEATURE_FLAGS } from 'dashboard/featureFlags';
import {
  getInboxChannelKey,
  INBOX_CHANNEL_PRESENTATION,
} from 'dashboard/helper/inbox';
import ContactCenterAPI from 'dashboard/api/jrcContactCenter';
import { useSipWebphone } from 'dashboard/routes/dashboard/webphone/useSipWebphone';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import MoreActions from 'dashboard/components/widgets/conversation/MoreActions.vue';
import ConversationSidebar from 'dashboard/components/widgets/conversation/ConversationSidebar.vue';
import CallWorkspace from 'dashboard/routes/dashboard/jrcContactCenter/views/CallWorkspace.vue';
import AgentStatePanel from 'dashboard/routes/dashboard/jrcContactCenter/views/AgentStatePanel.vue';
import InboxChannelGroups from './InboxChannelGroups.vue';
import InboxOriginLabel from './InboxOriginLabel.vue';
import InboxCustomerPanel from './InboxCustomerPanel.vue';
import { useQuickActionContext } from 'dashboard/components-next/layout/useQuickActionAccess';
import InboxContextContent from './InboxContextContent.vue';
import InboxQuickActions from './InboxQuickActions.vue';
import {
  agentStateLabels,
  pauseReasonLabels,
} from 'dashboard/routes/dashboard/jrcContactCenter/agentStateLabels';
import { useInboxCustomer360 } from './useInboxCustomer360';
import { useAttendanceClosing } from './useAttendanceClosing';
import PendingQualificationForm from './PendingQualificationForm.vue';
import EndingAttemptHistory from './EndingAttemptHistory.vue';
import QualificationDraftReview from './QualificationDraftReview.vue';
import QualificationDraftNavigation from './QualificationDraftNavigation.vue';
import QualificationHistory from './QualificationHistory.vue';
import InboxVoicePanel from './InboxVoicePanel.vue';
import InboxConversationTools from './InboxConversationTools.vue';
import InboxCustomerOverview from './InboxCustomerOverview.vue';
import { CHANNEL_APPEARANCE, WORKSPACE_APPEARANCE } from './inboxAppearance';
import {
  CONVERSATION_TOOLS,
  CONVERSATION_TOOL_KEYS,
} from './conversationTools';
import { useInboxListResize } from './useInboxListResize';
import { GLOBAL_VOICE_SHELL } from '../webphone/voiceShell';
import { activeVoiceAttendance } from './useActiveVoiceContext';
import VoiceCallSummary from './VoiceCallSummary.vue';
import AcwPolicyEditor from '../jrcContactCenter/components/AcwPolicyEditor.vue';

const props = defineProps({
  accountId: { type: Number, required: true },
  calls: { type: Array, default: () => [] },
  conversations: { type: Array, default: () => [] },
  channels: { type: Array, default: () => [] },
  assignees: { type: Array, default: () => [] },
  assigneeFilter: { type: String, default: 'me' },
  statuses: { type: Array, default: () => [] },
  statusFilter: { type: String, default: 'open' },
  channelFilter: { type: String, default: 'all' },
  currentCallId: { type: Number, default: null },
  currentConversationId: { type: Number, default: null },
  inboxFor: { type: Function, required: true },
  context: { type: Object, default: null },
  loading: { type: Boolean, default: false },
  voiceError: { type: Boolean, default: false },
  conversationError: { type: Boolean, default: false },
  canLoadMore: { type: Boolean, default: false },
  ready: { type: Boolean, default: true },
  softphoneAccess: { type: Boolean, default: false },
});
const emit = defineEmits([
  'selectCall',
  'selectConversation',
  'channelChange',
  'assigneeChange',
  'statusChange',
  'loadMore',
  'refresh',
  'retryConversations',
]);
const LeadCreateModal = defineAsyncComponent(
  () => import('dashboard/routes/dashboard/crm/views/leads/LeadCreateModal.vue')
);

const { t } = useI18n();
const store = useStore();
const labels = computed(() => inbox360Labels(t));
const agentLabels = computed(() => agentStateLabels(t));
const pauseLabels = computed(() => pauseReasonLabels(t));
const selectedChat = useMapGetter('getSelectedChat');
const currentUserId = useMapGetter('getCurrentUserID');
const currentUser = useMapGetter('getCurrentUser');
const closingAuthorityKey = computed(() =>
  JSON.stringify([
    currentUser.value?.id ?? currentUserId.value,
    currentUser.value?.type,
    accountMembershipAccess(
      currentUser.value?.accounts?.find(
        row => String(row.id) === String(props.accountId)
      )
    ),
    props.context?.capabilities,
  ])
);
const featureEnabled = useMapGetter('accounts/isFeatureEnabledonAccount');
const sip = useSipWebphone();
const globalVoiceShell = inject(GLOBAL_VOICE_SHELL, false);
const moreOpen = ref(false);
const voicePolicyDialog = ref(null);
const tab = ref('CONVERSATION');
const voiceSection = ref('journey');
const listOpen = ref(false);
const workspaceElement = ref(null);
const layoutElement = ref(null);
const { width: workspaceWidth } = useElementSize(layoutElement);
const { height: workspaceHeight } = useElementSize(workspaceElement);
// The full workspace includes the regular toolbar (56px) and padding (24px).
// Measuring its inner panel would feed density changes back into this decision.
const compactWorkspace = computed(
  () => workspaceHeight.value > 0 && workspaceHeight.value < 700
);
const conversationFocus = ref(false);
const listElement = ref(null);
const conversationScroll = ref(null);
const conversationEnd = ref(null);
const endVisible = ref(false);
useIntersectionObserver(
  conversationEnd,
  ([entry]) => {
    endVisible.value = entry?.isIntersecting === true;
  },
  { root: conversationScroll, rootMargin: '0px 0px 120px 0px' }
);
watch(
  [
    endVisible,
    () => props.canLoadMore,
    () => props.loading,
    () => props.conversationError,
    () => props.ready,
  ],
  ([visible, more, loading, error, ready]) => {
    if (visible && more && !loading && !error && ready) emit('loadMore');
  }
);
const customerElement = ref(null);
const workspaceTabsElement = ref(null);
const listResize = useInboxListResize(
  computed(() => props.accountId),
  currentUserId,
  layoutElement,
  customerElement,
  listElement
);
const {
  width: listWidth,
  widthClass: listWidthClass,
  maxWidth: listMaxWidth,
  dragging: listResizing,
} = listResize;
const phoneOpen = ref(false);
const voicePanel = ref(null);
const callDetails = ref(null);
const agent = ref(null);
const actionError = ref(false);
const qualification = ref('');
const scriptReply = ref('');
const pauseDialog = ref(null);
const customerDialog = ref(null);
const detailsDialog = ref(null);
const quickActions = ref(null);
const callWorkspace = ref(null);
const now = ref(Date.now());
const clock = setInterval(() => {
  now.value = Date.now();
}, 1000);
let agentGeneration = 0;
let actionGeneration = 0;
const canOperate = computed(
  () => props.context?.capabilities?.operate === true
);
const isVoice = computed(
  () => Boolean(props.currentCallId) && !phoneOpen.value
);
const voiceView = computed(() => isVoice.value || phoneOpen.value);
const focusConversation = computed(
  () => conversationFocus.value && !voiceView.value
);
const conversationFocusLabel = computed(() =>
  focusConversation.value
    ? t('JRC_CONTACT_CENTER.INBOX_360.RESTORE_LAYOUT')
    : t('JRC_CONTACT_CENTER.INBOX_360.EXPAND_CONVERSATION')
);
const customerColumnVisible = computed(
  () => workspaceWidth.value >= 1120 && !focusConversation.value
);
const toggleConversationFocus = () => {
  conversationFocus.value = !conversationFocus.value;
  listOpen.value = false;
  if (conversationFocus.value) tab.value = 'CONVERSATION';
};
watch(
  () => props.accountId,
  () => {
    conversationFocus.value = false;
  }
);
const listCalls = computed(() => {
  if (
    !props.softphoneAccess ||
    Number(sip.accountId.value) !== props.accountId ||
    !sip.hasCall.value ||
    props.calls.some(item => item.external_session_id === sip.callId.value)
  )
    return props.calls;
  let status = 'created';
  if (sip.established.value) status = 'connected';
  if (sip.held.value) status = 'held';
  if (sip.incoming.value) status = 'ringing';
  return [
    {
      id: 'live-sip',
      local: true,
      ani: sip.remoteNumber.value,
      status,
      duration: sip.established.value ? sip.duration.value : '',
      provider: 'sip',
    },
    ...props.calls,
  ];
});
const listTitle = computed(() => {
  if (props.channelFilter === 'voice')
    return t('JRC_CONTACT_CENTER.INBOX.CALLS_LOADED');
  const titles = {
    open: t('JRC_CONTACT_CENTER.INBOX.STATUS_TITLES.OPEN'),
    pending: t('JRC_CONTACT_CENTER.INBOX.STATUS_TITLES.PENDING'),
    all: t('JRC_CONTACT_CENTER.INBOX.STATUS_TITLES.ALL'),
  };
  return titles[props.statusFilter] || titles.open;
});
const listCount = computed(() =>
  props.channelFilter === 'voice'
    ? listCalls.value.length
    : props.conversations.length
);
const hasSelection = computed(
  () =>
    !phoneOpen.value &&
    Boolean(props.currentCallId || props.currentConversationId)
);
const conversation = computed(
  () =>
    props.conversations.find(item => item.id === props.currentConversationId) ||
    (selectedChat.value?.id === props.currentConversationId
      ? selectedChat.value
      : null)
);
const originInbox = computed(() =>
  conversation.value ? props.inboxFor(conversation.value) : null
);
const nativeConversationReady = computed(() =>
  Boolean(
    !phoneOpen.value &&
      props.currentConversationId &&
      selectedChat.value?.id === props.currentConversationId
  )
);
const nativeToolsReady = computed(
  () =>
    props.ready &&
    !voiceView.value &&
    nativeConversationReady.value &&
    Number(selectedChat.value?.account_id) === props.accountId
);
const visibleConversationTools = computed(() =>
  CONVERSATION_TOOLS.filter(
    item =>
      item.key !== 'macros' ||
      featureEnabled.value(props.accountId, FEATURE_FLAGS.MACROS) === true
  )
);
const toolDefinitions = Object.fromEntries(
  CONVERSATION_TOOLS.map(item => [item.key, item])
);
const workspaceLabels = computed(() => ({
  ...labels.value,
  ...(globalVoiceShell && voiceView.value
    ? {
        CONVERSATION: t('VOICE_V4.CALL_TAB'),
        OVERVIEW: t('VOICE_V4.CUSTOMER_TAB'),
        MORE: t('VOICE_V4.MORE'),
      }
    : {}),
  ...Object.fromEntries(
    CONVERSATION_TOOLS.map(item => [item.key, item.label(t)])
  ),
}));
const call = computed(() => callDetails.value?.call);
const contactId = computed(() => {
  if (phoneOpen.value) return null;
  if (!isVoice.value) return conversation.value?.meta?.sender?.id;
  if (
    ['error', 'restricted', 'unavailable'].includes(
      callDetails.value?.customerStatus
    )
  )
    return null;
  return call.value?.contact_id || null;
});
const hasUnlinkedPhoneCandidate = computed(
  () =>
    isVoice.value &&
    !call.value?.contact_id &&
    callDetails.value?.customer?.contacts?.length === 1 &&
    !callDetails.value?.customer?.ambiguous
);
const identity = computed(() => ({
  accountId: props.accountId,
  callId: props.currentCallId,
  conversationId: props.currentConversationId,
  contactId: contactId.value,
}));
const features = computed(() => ({
  crm: featureEnabled.value(props.accountId, FEATURE_FLAGS.JRC_CRM) === true,
  master:
    featureEnabled.value(props.accountId, FEATURE_FLAGS.JRC_CUSTOMER_MASTER) ===
    true,
}));
const {
  contact,
  company,
  addresses,
  crm,
  cases,
  loading: customerLoading,
  failed: customerFailed,
  unavailable,
} = useInboxCustomer360(identity, features);
const { crmAllowed } = useQuickActionContext();
const leadContact = computed(() => {
  const person = contact.value;
  if (
    !features.value.crm ||
    !crmAllowed.value ||
    voiceView.value ||
    customerLoading.value ||
    !props.currentConversationId ||
    !person?.id ||
    Number(person.id) !== Number(contactId.value) ||
    person.additional_attributes?.jrc_broker_recipient_kind === 'GROUP' ||
    /^jrc-group-|@g\.us$/i.test(person.identifier || '')
  )
    return null;
  const matchedCompany = company.value;
  return {
    ...person,
    company_id: matchedCompany?.id || person.company_id,
    company: matchedCompany || person.company,
  };
});
const activeLead = ref(false);
watch(
  [
    () => props.accountId,
    () => props.currentConversationId,
    currentUserId,
    () => leadContact.value?.id,
  ],
  () => {
    activeLead.value = false;
  }
);
const openContactLead = () => {
  if (leadContact.value) activeLead.value = true;
};
const whatsappTarget = computed(() => {
  const item = props.conversations.find(
    conversationItem =>
      conversationItem.meta?.sender?.id === identity.value.contactId &&
      getInboxChannelKey(props.inboxFor(conversationItem)) === 'whatsapp'
  );
  return item
    ? {
        name: 'inbox_view_conversation',
        params: {
          accountId: props.accountId,
          type: 'conversation',
          id: item.id,
        },
        query: { assignee: props.assigneeFilter },
      }
    : null;
});
const customerProps = computed(() => ({
  accountId: props.accountId,
  contact: contact.value,
  company: company.value,
  addresses: addresses.value,
  crm: crm.value,
  cases: cases.value,
  loading: customerLoading.value,
  failed:
    customerFailed.value ||
    (isVoice.value && callDetails.value?.customerStatus === 'error'),
  unavailable: unavailable.value,
  crmEnabled: features.value.crm,
  canCreateLead: !!leadContact.value,
  interaction: isVoice.value
    ? { callSessionId: props.currentCallId }
    : { conversationId: props.currentConversationId },
  whatsappTarget: whatsappTarget.value,
}));
const categories = computed(() => [
  ...new Set(cases.value.map(item => item.category).filter(Boolean)),
]);
const channelKey = computed(() =>
  isVoice.value
    ? 'voice'
    : getInboxChannelKey(props.inboxFor(conversation.value || {}))
);
const isWhatsApp = computed(() => channelKey.value === 'whatsapp');
const requiresWhatsAppClosing = computed(() => {
  if (!props.context || voiceView.value) return false;
  const inbox = props.inboxFor(conversation.value || {});
  const type = inbox.channel_type || inbox.channelType;
  return (
    type === 'Channel::Whatsapp' ||
    (type === 'Channel::TwilioSms' && inbox.medium === 'whatsapp')
  );
});
const supportsClosing = computed(
  () =>
    Boolean(props.context) && (isVoice.value || requiresWhatsAppClosing.value)
);
const voiceExtraTabs = computed(() => [
  'CUSTOMER_DATA',
  'ORDERS',
  'CASES',
  ...(supportsClosing.value ? ['CLOSING'] : []),
]);
const workspaceTabs = computed(() =>
  globalVoiceShell && voiceView.value
    ? ['CONVERSATION', 'OVERVIEW', 'HISTORY', 'TASKS', 'MORE']
    : [
        'CONVERSATION',
        'OVERVIEW',
        'SCRIPT',
        'CUSTOMER_DATA',
        'ORDERS',
        'CASES',
        'HISTORY',
        'TASKS',
        ...visibleConversationTools.value.map(item => item.key),
        ...(supportsClosing.value ? ['CLOSING'] : []),
      ]
);
const selectWorkspaceTab = key => {
  if (key === 'MORE') {
    moreOpen.value = !moreOpen.value;
    return;
  }
  moreOpen.value = false;
  if (CONVERSATION_TOOL_KEYS.has(key) && !nativeToolsReady.value) return;
  tab.value = key;
  voiceSection.value = { CASES: 'case', TASKS: 'callback' }[key] || 'journey';
};
watch(
  [nativeToolsReady, workspaceTabs],
  () => {
    if (
      CONVERSATION_TOOL_KEYS.has(tab.value) &&
      (!nativeToolsReady.value || !workspaceTabs.value.includes(tab.value))
    )
      tab.value = 'CONVERSATION';
  },
  { flush: 'sync' }
);
const scrollWorkspaceTabs = direction =>
  workspaceTabsElement.value?.scrollBy?.({
    left: direction * 280,
    behavior: 'smooth',
  });
const channel = computed(() =>
  isVoice.value
    ? props.channels.find(item => item.key === 'voice')
    : INBOX_CHANNEL_PRESENTATION[channelKey.value]
);
const customerName = computed(
  () =>
    company.value?.trade_name ||
    company.value?.name ||
    contact.value?.name ||
    conversation.value?.meta?.sender?.name ||
    ''
);
const title = computed(() =>
  isVoice.value
    ? call.value?.ani ||
      call.value?.dnis ||
      props.calls.find(item => item.id === props.currentCallId)?.ani ||
      `#${props.currentCallId}`
    : customerName.value || `#${props.currentConversationId}`
);
const callLabels = computed(() => callStateLabels(t));
const conversationLabels = computed(() => conversationStateLabels(t));
const statusLabel = computed(() =>
  isVoice.value
    ? callLabels.value[
        call.value?.status ||
          props.calls.find(item => item.id === props.currentCallId)?.status
      ]
    : conversationLabels.value[conversation.value?.status]
);
const duration = computed(() => {
  const start = call.value?.answered_at;
  const end = call.value?.ended_at
    ? new Date(call.value.ended_at).getTime()
    : now.value;
  if (!start) return '';
  const seconds = start
    ? Math.max(0, Math.floor((end - new Date(start).getTime()) / 1000))
    : 0;
  return [
    Math.floor(seconds / 3600),
    Math.floor(seconds / 60) % 60,
    seconds % 60,
  ]
    .map(value => String(value).padStart(2, '0'))
    .join(':');
});
// Never operate the singleton webphone for a different call or account.
const matchingSip = computed(
  () =>
    props.softphoneAccess &&
    canOperate.value &&
    props.context?.provider?.capabilities?.sip_webrtc === 'available' &&
    Number(sip.accountId.value) === props.accountId &&
    Boolean(call.value?.external_session_id) &&
    call.value.external_session_id === sip.callId.value
);
const phoneError = computed(() =>
  matchingSip.value ? sip.errorMessage.value : ''
);
const voiceActions = computed(() => [
  {
    key: 'HANGUP',
    icon: 'i-lucide-phone-off',
    enabled: matchingSip.value && sip.hasCall.value,
    action: () => sip.hangup(),
    danger: true,
  },
]);
const runAction = async action => {
  if (!action.enabled) return;
  const version = actionGeneration;
  const key = [
    props.accountId,
    props.currentCallId,
    props.currentConversationId,
  ].join(':');
  actionError.value = false;
  try {
    await action.action();
  } catch {
    if (
      version === actionGeneration &&
      key ===
        [
          props.accountId,
          props.currentCallId,
          props.currentConversationId,
        ].join(':')
    )
      actionError.value = true;
  }
};
const closing = useAttendanceClosing({
  props,
  authorityKey: closingAuthorityKey,
  enabled: computed(() => Boolean(props.context)),
  supportsClosing,
  isVoice,
  now,
  showClosing: () => {
    tab.value = 'CLOSING';
  },
  restoreSelection: record => {
    if (
      record.call_session_id &&
      Number(record.call_session_id) !== props.currentCallId
    )
      emit('selectCall', { id: Number(record.call_session_id) });
    if (
      record.conversation_display_id &&
      Number(record.conversation_display_id) !== props.currentConversationId
    )
      emit('selectConversation', {
        id: Number(record.conversation_display_id),
      });
  },
});
const {
  reason: closingReason,
  result: closingResult,
  note: closingNote,
  pending: closingPending,
  records: closingRecords,
  error: closingError,
  saving: closingSaving,
  blocked: closingBlocked,
  writeFailure: closingWriteFailure,
  overdue: acwOverdue,
  limit: acwLimitSeconds,
  elapsed: acwElapsedSeconds,
} = closing;
const {
  conflict: closingDraftConflict,
  saved: closingDraftSaved,
  canSave: closingCanSaveDraft,
  canReapply: closingCanReapplyDraft,
  canUseRemote: closingCanUseRemoteDraft,
  remote: closingRemoteDraft,
} = closing.draft;
const closingWriteErrorMessage = computed(() => {
  if (closingWriteFailure.value === 'conflicting_acw_rules')
    return t('JRC_CONTACT_CENTER.ACW_OPERATION.DRAFT_RULE_CONFLICT');
  if (closingWriteFailure.value === 'attendance_cycle_conflict')
    return t('JRC_CONTACT_CENTER.ACW_OPERATION.DRAFT_CYCLE_CONFLICT');
  return t('JRC_CONTACT_CENTER.ACW_OPERATION.SAVE_ERROR');
});
const displayAgent = computed(() =>
  closing.unverified.value ? null : closing.agent.value || agent.value
);
watch(
  () => closing.unverified.value && closing.error.value,
  unverified => {
    if (!unverified) return;
    agentGeneration += 1;
    agent.value = null;
  },
  { flush: 'sync' }
);
const pausedElapsed = computed(() => {
  const seconds =
    Math.max(
      0,
      Math.floor(
        (now.value - new Date(displayAgent.value?.started_at).getTime()) / 1000
      )
    ) || 0;
  return [
    Math.floor(seconds / 3600),
    Math.floor(seconds / 60) % 60,
    seconds % 60,
  ]
    .map(value => String(value).padStart(2, '0'))
    .join(':');
});

const formatSeconds = seconds =>
  [Math.floor(seconds / 60), seconds % 60]
    .map(value => String(value).padStart(2, '0'))
    .join(':');
watch(closing.attendance, value => {
  if (
    isVoice.value &&
    value?.id === props.currentCallId &&
    callDetails.value?.call
  ) {
    callDetails.value = {
      ...callDetails.value,
      call: { ...callDetails.value.call, ...value },
    };
  }
});
const startClosing = async () => {
  if (!supportsClosing.value) return;
  if (isVoice.value) {
    const hangup = voiceActions.value.find(action => action.key === 'HANGUP');
    if (!hangup?.enabled) {
      actionError.value = true;
      return;
    }
    const account = props.accountId;
    const attendance = props.currentCallId;
    const version = actionGeneration;
    await runAction(hangup);
    if (
      version === actionGeneration &&
      account === props.accountId &&
      attendance === props.currentCallId
    ) {
      if (phoneError.value) actionError.value = true;
      if (!actionError.value) await closing.load();
    }
    return;
  }
  await closing.start();
};
const finishClosing = async () => {
  const key = [
    props.accountId,
    props.currentCallId,
    props.currentConversationId,
  ].join(':');
  const persisted = await closing.complete();
  if (
    !persisted ||
    key !==
      [props.accountId, props.currentCallId, props.currentConversationId].join(
        ':'
      )
  )
    return;
  if (isWhatsApp.value) {
    store.commit('CHANGE_CONVERSATION_STATUS', {
      conversationId: props.currentConversationId,
      status: 'resolved',
      snoozedUntil: null,
    });
  }
  tab.value = 'CLOSING';
  emit('refresh');
};
watch([() => call.value?.status, () => sip.hasCall.value], () => {
  if (isVoice.value) closing.load();
});
const openQuick = kind => quickActions.value.open(kind);
const insertReply = content => {
  if (isVoice.value) {
    scriptReply.value = content;
    tab.value = 'SCRIPT';
    return;
  }
  if (nativeConversationReady.value)
    emitter.emit(BUS_EVENTS.INSERT_INTO_NORMAL_EDITOR, content);
};
const qualify = async value => {
  qualification.value = value;
  if (isVoice.value) {
    tab.value = 'CASES';
    voiceSection.value = 'case';
    const version = actionGeneration;
    await nextTick();
    if (version === actionGeneration) callWorkspace.value?.setCategory(value);
  }
};
const showTab = value => {
  tab.value = value;
  customerDialog.value?.close();
};
const openPhone = () => {
  if (closing.loading.value) return;
  const native = props.calls.find(
    item =>
      item.external_session_id &&
      item.external_session_id === sip.callId.value &&
      sip.hasCall.value
  );
  if (!closing.allowSelection('voice', native?.id || null)) return;
  listOpen.value = false;
  tab.value = 'CONVERSATION';
  if (native) {
    phoneOpen.value = false;
    emit('selectCall', native);
  } else phoneOpen.value = true;
};
const selectCall = value => {
  if (value.local) {
    openPhone();
    return;
  }
  if (!closing.allowSelection('voice', value.id)) return;
  phoneOpen.value = false;
  listOpen.value = false;
  emit('selectCall', value);
};
const selectConversation = value => {
  if (!closing.allowSelection('whatsapp', value.id)) return;
  phoneOpen.value = false;
  listOpen.value = false;
  emit('selectConversation', value);
};
const loaded = value => {
  if (value?.call?.id !== props.currentCallId) return;
  if (closing.attendance.value?.id === value.call.id) {
    value = { ...value, call: { ...value.call, ...closing.attendance.value } };
  }
  callDetails.value = value;
  if (value?.agent && !closing.unverified.value) agent.value = value.agent;
};
const updateCall = record => {
  if (record.id === props.currentCallId && callDetails.value)
    callDetails.value = {
      ...callDetails.value,
      call: { ...callDetails.value.call, ...record },
    };
};
const pendingIncoming = computed(
  () =>
    props.softphoneAccess &&
    Number(sip.accountId.value) === props.accountId &&
    sip.incoming.value &&
    Boolean(
      closing.pending.value ||
        closing.pendingAttendance.value ||
        closing.unverified.value
    )
);
const rejectPendingIncoming = () => {
  if (pendingIncoming.value) sip.reject();
};
watch([() => sip.incoming.value, closing.loading], () => {
  if (
    !globalVoiceShell &&
    sip.incoming.value &&
    !closing.loading.value &&
    props.softphoneAccess &&
    Number(sip.accountId.value) === props.accountId
  )
    openPhone();
});
watch(activeVoiceAttendance, value => {
  if (
    !globalVoiceShell ||
    value?.status !== 'linked' ||
    value.accountId !== props.accountId ||
    value.sessionId !== sip.callId.value
  )
    return;
  if (
    phoneOpen.value &&
    closing.allowSelection('voice', Number(value.record.id))
  ) {
    phoneOpen.value = false;
    emit('selectCall', value.record);
  }
  if (Number(value.record.id) === props.currentCallId)
    loaded({
      call: value.record,
      customer: value.customer,
      customerStatus: value.customer?.status,
    });
});
watch([() => props.calls, () => sip.callId.value], () => {
  if (
    phoneOpen.value &&
    sip.hasCall.value &&
    props.calls.some(item => item.external_session_id === sip.callId.value)
  )
    openPhone();
});

watch(
  () => [props.accountId, props.currentCallId, props.currentConversationId],
  () => {
    actionGeneration += 1;
    phoneOpen.value = false;
    moreOpen.value = false;
    tab.value = 'CONVERSATION';
    voiceSection.value = 'journey';
    callDetails.value = null;
    qualification.value = '';
    scriptReply.value = '';
    actionError.value = false;
    pauseDialog.value?.close();
    customerDialog.value?.close();
    detailsDialog.value?.close();
  }
);
watch(
  () => [props.accountId, closingAuthorityKey.value, Boolean(props.context)],
  async () => {
    agentGeneration += 1;
    const version = agentGeneration;
    agent.value = null;
    if (!props.context) return;
    try {
      const response = await ContactCenterAPI.agentState(props.accountId);
      if (version === agentGeneration) agent.value = response.data.item;
    } catch {
      if (version === agentGeneration) agent.value = null;
    }
  },
  { immediate: true }
);
onBeforeUnmount(() => {
  actionGeneration += 1;
  agentGeneration += 1;
  clearInterval(clock);
});
</script>

<template>
  <section
    ref="workspaceElement"
    class="relative flex h-full min-h-0 w-full min-w-0 flex-col overflow-hidden bg-n-background"
    data-testid="hoya-inbox-workspace"
  >
    <QualificationDraftNavigation
      :enabled="Boolean(context) && supportsClosing"
      :dirty="closing.draft.dirty.value"
      :conflict="closingDraftConflict"
      :saving="closingSaving"
      :authority-key="closingAuthorityKey"
    />
    <header
      class="flex shrink-0 items-center gap-2 overflow-x-auto border-b border-n-weak bg-n-solid-1 px-3"
      :class="compactWorkspace ? 'min-h-11 py-1' : 'min-h-14 py-2'"
      :aria-label="t('JRC_CONTACT_CENTER.INBOX_360.OPERATIONAL_BAR')"
    >
      <button
        type="button"
        class="grid size-8 shrink-0 place-items-center rounded-md border border-n-weak text-n-slate-11"
        :class="focusConversation ? '' : 'xl:hidden'"
        :aria-label="t('JRC_CONTACT_CENTER.INBOX_360.TOGGLE_LIST')"
        :aria-expanded="listOpen"
        @click="listOpen = !listOpen"
      >
        <span class="i-lucide-panel-left size-4" />
      </button>
      <MoreActions
        v-if="nativeConversationReady"
        class="shrink-0"
        :request-closing="requiresWhatsAppClosing ? startClosing : null"
      />
      <button
        v-if="!globalVoiceShell"
        type="button"
        :disabled="!canOperate"
        class="flex h-8 shrink-0 items-center gap-2 rounded-md border border-n-amber-6 bg-n-amber-2 px-2.5 text-xs font-semibold text-n-amber-11 hover:bg-n-amber-3 disabled:opacity-40"
        @click="pauseDialog.open()"
      >
        <span class="i-lucide-pause size-3.5" />
        {{ displayAgent?.state === 'paused' ? labels.RESUME : labels.PAUSE }}
      </button>
      <span
        v-if="!globalVoiceShell"
        class="hidden shrink-0 items-center gap-2 border-l border-n-weak px-2 text-xs text-n-slate-11 2xl:flex"
      >
        <span
          class="size-2 rounded-full"
          :class="
            displayAgent?.state === 'paused'
              ? 'bg-n-amber-9'
              : displayAgent?.state === 'available'
                ? 'bg-n-teal-9'
                : 'bg-n-slate-8'
          "
        />
        {{
          displayAgent?.state === 'paused'
            ? t('JRC_CONTACT_CENTER.COMMON.CODE_DETAIL', {
                code: pauseLabels[agent.reason_code],
                detail: pausedElapsed,
              })
            : agentLabels[displayAgent?.state || 'offline']
        }}
      </span>
      <button
        type="button"
        :disabled="!hasSelection"
        class="flex h-8 min-w-28 max-w-56 flex-1 items-center gap-2 rounded-md border border-n-blue-6 bg-n-blue-2 px-2.5 text-left text-xs font-semibold text-n-blue-11 hover:bg-n-blue-3 disabled:opacity-40"
        @click="openQuick('QUALIFICATIONS')"
      >
        <span class="i-lucide-tag size-4 shrink-0 text-n-brand" />
        <span class="truncate">
          {{
            qualification || t('JRC_CONTACT_CENTER.INBOX_360.QUALIFICATIONS')
          }}
        </span>
        <span class="i-lucide-chevron-down ml-auto size-3 shrink-0" />
      </button>
      <button
        v-if="isVoice"
        type="button"
        :disabled="!hasSelection"
        class="flex h-8 shrink-0 items-center gap-2 rounded-md border border-n-violet-6 bg-n-violet-2 px-2.5 text-xs font-semibold text-n-violet-11 hover:bg-n-violet-3 disabled:opacity-40"
        :aria-label="t('JRC_CONTACT_CENTER.INBOX_360.REPLIES')"
        :title="t('JRC_CONTACT_CENTER.INBOX_360.REPLIES')"
        @click="openQuick('REPLIES')"
      >
        <span class="i-lucide-message-square-text size-4" />
        <span class="hidden 2xl:inline">
          {{ t('JRC_CONTACT_CENTER.INBOX_360.REPLIES') }}
        </span>
      </button>
      <RouterLink
        :to="{ name: 'search', params: { accountId } }"
        class="grid size-8 shrink-0 place-items-center rounded-md border border-n-weak text-n-slate-11"
        :aria-label="t('JRC_CONTACT_CENTER.INBOX.SEARCH')"
      >
        <span class="i-lucide-search size-4" />
      </RouterLink>
      <button
        v-if="hasSelection && !voiceView"
        type="button"
        data-conversation-focus
        class="ml-auto flex h-8 shrink-0 items-center gap-2 rounded-md border border-n-weak px-2.5 text-xs font-semibold text-n-slate-12 hover:bg-n-slate-3 focus-visible:ring-2 focus-visible:ring-n-brand"
        :aria-pressed="focusConversation"
        :aria-label="conversationFocusLabel"
        @click="toggleConversationFocus"
      >
        <span
          :class="
            focusConversation ? 'i-lucide-minimize-2' : 'i-lucide-maximize-2'
          "
          class="size-4"
        />
        <span class="hidden sm:inline">{{ conversationFocusLabel }}</span>
      </button>
      <RouterLink
        v-if="isVoice"
        :to="{ name: 'ramal_index', params: { accountId } }"
        class="ml-auto flex h-8 shrink-0 items-center gap-2 rounded-md bg-n-brand px-3 text-xs font-semibold text-white"
      >
        <span class="i-lucide-headset size-4" />
        <span class="hidden 2xl:inline">
          {{ t('JRC_CONTACT_CENTER.INBOX_360.WEBPHONE') }}
        </span>
      </RouterLink>
    </header>
    <p
      v-if="actionError || phoneError"
      role="alert"
      class="m-0 shrink-0 bg-n-ruby-2 px-4 py-2 text-xs text-n-ruby-11"
    >
      {{ phoneError || t('JRC_CONTACT_CENTER.COMMON.ERROR') }}
    </p>
    <div
      ref="layoutElement"
      class="relative flex min-h-0 min-w-0 flex-1 bg-n-slate-2"
      :class="
        focusConversation
          ? 'gap-0 p-1'
          : compactWorkspace
            ? 'gap-2 p-1.5'
            : 'gap-3 p-3'
      "
    >
      <aside
        :id="`attendance-list-${accountId}`"
        ref="listElement"
        class="z-20 h-full min-h-0 shrink-0 flex-col overflow-hidden rounded-lg border border-n-weak bg-n-solid-1"
        :class="[
          listWidthClass,
          focusConversation
            ? ''
            : 'xl:relative xl:inset-auto xl:z-auto xl:flex',
          listOpen ? 'absolute inset-y-2 left-2 flex w-72 shadow-xl' : 'hidden',
        ]"
        data-testid="inbox-list"
      >
        <header class="border-b border-n-blue-6 bg-n-blue-2 p-3">
          <div class="flex items-center justify-between gap-2">
            <h1 class="m-0 text-xs font-semibold leading-5 text-n-slate-12">
              {{
                t('JRC_CONTACT_CENTER.INBOX_360.LABEL_COUNT', {
                  label: listTitle,
                  count: listCount,
                })
              }}
            </h1>
            <button
              v-if="
                softphoneAccess && context?.capabilities?.configure === true
              "
              type="button"
              data-voice-settings
              :aria-label="t('VOICE_V4.VOICE_SETTINGS')"
              :title="t('VOICE_V4.VOICE_SETTINGS')"
              class="grid size-9 shrink-0 place-items-center rounded-lg text-n-brand hover:bg-n-blue-3 focus-visible:ring-2 focus-visible:ring-n-brand"
              @click="voicePolicyDialog.open()"
            >
              <span class="i-lucide-settings-2 size-4" aria-hidden="true" />
            </button>
            <button
              v-if="listOpen"
              type="button"
              class="grid size-6 shrink-0 place-items-center text-n-slate-10"
              :class="focusConversation ? '' : 'xl:hidden'"
              :aria-label="t('DIALOG.BUTTONS.CANCEL')"
              @click="listOpen = false"
            >
              <span class="i-lucide-x size-4" />
            </button>
          </div>
          <p
            v-if="channelFilter === 'all' && listCalls.length"
            class="m-0 mt-1 text-[11px] text-n-slate-10"
          >
            {{
              t('JRC_CONTACT_CENTER.INBOX.VOICE_LOADED_COUNT', {
                count: listCalls.length,
              })
            }}
          </p>
          <div class="mt-2 flex gap-1.5">
            <select
              :value="assigneeFilter"
              :aria-label="t('JRC_CONTACT_CENTER.INBOX.ASSIGNEE_FILTER_LABEL')"
              class="h-8 min-w-0 flex-1 rounded-md border border-n-weak bg-n-solid-1 px-1.5 !py-0 text-[11px] text-n-slate-11"
              @change="emit('assigneeChange', $event.target.value)"
            >
              <option
                v-for="option in assignees"
                :key="option.key"
                :value="option.key"
              >
                {{ option.label }}
              </option>
            </select>
            <select
              :value="channelFilter"
              :aria-label="t('JRC_CONTACT_CENTER.INBOX.CHANNEL_FILTER_LABEL')"
              class="h-8 min-w-0 flex-1 rounded-md border border-n-weak bg-n-solid-1 px-1.5 !py-0 text-[11px] text-n-slate-11"
              @change="emit('channelChange', $event.target.value)"
            >
              <option
                v-for="option in channels"
                :key="option.key"
                :value="option.key"
              >
                {{ option.label }}
              </option>
            </select>
          </div>
          <select
            v-if="channelFilter !== 'voice'"
            :value="statusFilter"
            :aria-label="t('JRC_CONTACT_CENTER.INBOX.STATUS_FILTER_LABEL')"
            class="mt-1.5 h-8 w-full min-w-0 rounded-md border border-n-weak bg-n-solid-1 px-1.5 !py-0 text-[11px] text-n-slate-11"
            data-testid="conversation-status-filter"
            @change="emit('statusChange', $event.target.value)"
          >
            <option
              v-for="option in statuses"
              :key="option.key"
              :value="option.key"
            >
              {{ option.label }}
            </option>
          </select>
        </header>
        <div
          ref="conversationScroll"
          data-conversation-scroll
          class="min-h-0 flex-1 overflow-y-auto bg-n-slate-2 p-2.5"
        >
          <InboxChannelGroups
            :calls="listCalls"
            :conversations="conversations"
            :channels="channels"
            :channel-filter="channelFilter"
            :inbox-for="inboxFor"
            :current-call-id="phoneOpen ? 'live-sip' : currentCallId"
            :current-conversation-id="currentConversationId"
            :selected-customer-name="customerName"
            :now="now"
            @select-call="selectCall"
            @select-conversation="selectConversation"
          />
          <div v-if="loading" class="flex justify-center py-5">
            <Spinner />
          </div>
          <div
            v-else-if="conversationError"
            role="alert"
            class="rounded-lg border border-n-amber-6 bg-n-amber-2 p-3 text-xs text-n-amber-11"
          >
            <p class="m-0">{{ t('CHAT_LIST.LOAD_ERROR') }}</p>
            <button
              type="button"
              class="mt-2 min-h-9 rounded-lg px-3 font-semibold hover:bg-n-amber-3"
              @click="emit('retryConversations')"
            >
              {{ t('CHAT_LIST.RETRY') }}
            </button>
          </div>
          <p
            v-else-if="voiceError"
            role="alert"
            class="p-3 text-xs text-n-ruby-11"
          >
            {{ t('JRC_CONTACT_CENTER.COMMON.ERROR') }}
          </p>
          <button
            v-if="canLoadMore"
            type="button"
            class="w-full rounded-md border border-n-weak py-2 text-xs text-n-brand"
            @click="emit('loadMore')"
          >
            {{ t('JRC_CONTACT_CENTER.INBOX.LOAD_MORE') }}
          </button>
          <div ref="conversationEnd" class="h-px" aria-hidden="true" />
        </div>
      </aside>
      <div
        v-if="!focusConversation"
        role="separator"
        tabindex="0"
        aria-orientation="vertical"
        :aria-controls="`attendance-list-${accountId}`"
        :aria-label="t('JRC_CONTACT_CENTER.INBOX_360.RESIZE_LIST')"
        :aria-valuemin="listResize.minWidth"
        :aria-valuemax="listMaxWidth"
        :aria-valuenow="listWidth"
        :title="t('JRC_CONTACT_CENTER.INBOX_360.RESIZE_LIST_HINT')"
        class="group hidden w-2 shrink-0 cursor-col-resize touch-none select-none items-center justify-center rounded-md outline-none hover:bg-n-blue-3 focus-visible:bg-n-blue-3 focus-visible:ring-2 focus-visible:ring-n-brand xl:flex"
        :class="{ 'bg-n-blue-3': listResizing }"
        data-testid="attendance-list-resizer"
        @pointerdown="listResize.start"
        @pointermove="listResize.move"
        @pointerup="listResize.end"
        @pointercancel="listResize.end"
        @lostpointercapture="listResize.end"
        @keydown="listResize.keydown"
        @dblclick="listResize.reset"
      >
        <span
          class="h-10 w-1 rounded-full bg-n-slate-5 group-hover:bg-n-brand group-focus-visible:bg-n-brand"
        />
      </div>
      <main
        class="flex min-h-0 min-w-0 flex-1 flex-col overflow-hidden rounded-lg border border-n-weak bg-n-solid-1"
        data-testid="interaction-workspace"
      >
        <header
          class="flex shrink-0 flex-wrap items-center justify-between text-white"
          :class="[
            (
              CHANNEL_APPEARANCE[voiceView ? 'voice' : channelKey] ||
              CHANNEL_APPEARANCE.default
            ).banner,
            compactWorkspace
              ? 'min-h-10 gap-2 px-3 py-1'
              : 'min-h-12 gap-3 px-4 py-2',
          ]"
        >
          <div
            class="flex min-w-0 basis-full items-center gap-2.5 sm:basis-auto"
          >
            <span
              class="size-5 shrink-0"
              :class="
                voiceView ? 'i-lucide-phone' : channel?.icon || 'i-lucide-inbox'
              "
            />
            <h2 class="m-0 truncate text-sm font-medium text-white">
              {{
                (voiceView && !globalVoiceShell) || !hasSelection
                  ? t('JRC_CONTACT_CENTER.INBOX.TITLE')
                  : title
              }}
              <span
                v-if="hasSelection && !voiceView"
                class="ml-2 text-xs opacity-80"
              >
                {{ statusLabel }}
              </span>
            </h2>
          </div>
          <span
            v-if="
              !globalVoiceShell &&
              voiceView &&
              (voicePanel?.duration || (isVoice && duration))
            "
            class="flex shrink-0 items-center gap-2 text-xs tabular-nums"
          >
            <span class="size-2 rounded-full bg-n-ruby-9" />
            {{ voicePanel?.duration || (isVoice ? duration : '') }}
          </span>
          <span
            v-else-if="hasSelection"
            class="shrink-0 rounded-full bg-white/15 px-2 py-1 text-[10px]"
          >
            {{ channel?.label }}
          </span>
          <button
            v-if="
              (!globalVoiceShell &&
                ((voiceView && voicePanel?.canEnd) ||
                  (isVoice &&
                    call &&
                    !['ended', 'failed'].includes(call.status)))) ||
              (requiresWhatsAppClosing && conversation?.status !== 'resolved')
            "
            type="button"
            :aria-label="
              voiceView
                ? t('JRC_CONTACT_CENTER.INBOX_360.HANGUP')
                : t('JRC_CONTACT_CENTER.INBOX_360.END_ATTENDANCE')
            "
            class="ml-auto flex h-8 shrink-0 items-center gap-2 rounded-md bg-n-ruby-9 px-3 text-xs font-semibold text-white hover:bg-n-ruby-10"
            :disabled="closingSaving || (voiceView && !voicePanel?.canEnd)"
            @click="phoneOpen ? voicePanel?.endCall() : startClosing()"
          >
            <span
              class="size-4"
              :class="
                voiceView ? 'i-lucide-phone-off' : 'i-lucide-message-square-off'
              "
            />
            {{
              voiceView
                ? t('JRC_CONTACT_CENTER.INBOX_360.END_CALL')
                : t('JRC_CONTACT_CENTER.INBOX_360.END_ATTENDANCE')
            }}
          </button>
          <button
            v-if="globalVoiceShell && isVoice && supportsClosing"
            type="button"
            :disabled="closingSaving"
            class="ml-auto min-h-10 rounded-lg border border-white/30 px-3 text-xs font-semibold focus-visible:ring-2 focus-visible:ring-white"
            :aria-label="t('VOICE_V4.ATTENDANCE_ACTIONS')"
            @click="tab = 'CLOSING'"
          >
            {{ t('VOICE_V4.FINALIZE') }}
          </button>
          <button
            v-if="!customerColumnVisible"
            type="button"
            class="grid size-8 shrink-0 place-items-center rounded-md bg-white/15 text-white"
            :aria-label="t('JRC_CONTACT_CENTER.INBOX_360.CUSTOMER')"
            @click="customerDialog.open()"
          >
            <span class="i-lucide-contact-round size-4" />
          </button>
        </header>
        <p
          v-if="hasUnlinkedPhoneCandidate"
          role="status"
          data-hoya-phone-candidate
          class="m-0 shrink-0 border-b border-n-amber-5 bg-n-amber-2 p-3 text-xs text-n-amber-11"
        >
          {{ t('JRC_CONTACT_CENTER.CALL.PHONE_CANDIDATE') }}
        </p>
        <div
          v-show="!focusConversation"
          class="flex min-w-0 shrink-0 border-b border-n-blue-6 bg-n-slate-2 p-1"
        >
          <button
            type="button"
            class="grid w-7 shrink-0 place-items-center text-n-slate-10 hover:bg-n-blue-2"
            :aria-label="t('JRC_CONTACT_CENTER.INBOX_360.PREVIOUS_TABS')"
            @click="scrollWorkspaceTabs(-1)"
          >
            <span class="i-lucide-chevron-left size-4" />
          </button>
          <nav
            ref="workspaceTabsElement"
            class="flex min-w-0 flex-1 items-center gap-2 overflow-x-auto px-1 py-1"
            :class="compactWorkspace ? 'min-h-9' : 'min-h-12'"
            :aria-label="t('JRC_CONTACT_CENTER.INBOX_360.WORKSPACE_TABS')"
          >
            <button
              v-for="key in workspaceTabs"
              :key="key"
              type="button"
              class="flex shrink-0 items-center whitespace-nowrap rounded-lg border px-3 py-1.5 text-xs font-semibold transition focus-visible:ring-2 focus-visible:ring-n-brand disabled:cursor-not-allowed disabled:opacity-40"
              :class="
                tab === key
                  ? (
                      WORKSPACE_APPEARANCE[key] ||
                      WORKSPACE_APPEARANCE.CONVERSATION
                    ).active
                  : (
                      WORKSPACE_APPEARANCE[key] ||
                      WORKSPACE_APPEARANCE.CONVERSATION
                    ).idle
              "
              :aria-pressed="tab === key"
              :data-workspace-tab="key"
              :aria-label="workspaceLabels[key]"
              :title="workspaceLabels[key]"
              :disabled="
                (CONVERSATION_TOOL_KEYS.has(key) && !nativeToolsReady) ||
                (key === 'OVERVIEW' && (!hasSelection || !contactId))
              "
              :data-conversation-tool="
                CONVERSATION_TOOL_KEYS.has(key) ? key : undefined
              "
              @click="selectWorkspaceTab(key)"
            >
              <template v-if="toolDefinitions[key]">
                <span
                  :class="toolDefinitions[key].icon"
                  class="mr-1 inline-block size-3.5 align-middle"
                />
                {{ toolDefinitions[key].short(t) }}
              </template>
              <span v-else class="hidden 2xl:inline">
                <span
                  v-if="key === 'OVERVIEW'"
                  class="i-lucide-layout-dashboard mr-1 inline-block size-4 align-middle"
                />
                {{ workspaceLabels[key] }}
              </span>
              <span v-if="!toolDefinitions[key]" class="2xl:hidden">
                {{
                  key === 'SCRIPT'
                    ? t('JRC_CONTACT_CENTER.INBOX_360.SCRIPT_SHORT')
                    : key === 'CUSTOMER_DATA'
                      ? labels.CUSTOMER
                      : workspaceLabels[key]
                }}
              </span>
            </button>
          </nav>
          <button
            type="button"
            class="grid w-7 shrink-0 place-items-center text-n-slate-10 hover:bg-n-blue-2"
            :aria-label="t('JRC_CONTACT_CENTER.INBOX_360.NEXT_TABS')"
            @click="scrollWorkspaceTabs(1)"
          >
            <span class="i-lucide-chevron-right size-4" />
          </button>
        </div>
        <div
          v-if="moreOpen && globalVoiceShell && voiceView"
          class="flex flex-wrap gap-2 border-b border-n-weak bg-n-slate-2 p-3"
          :aria-label="t('VOICE_V4.MORE')"
        >
          <button
            v-for="key in voiceExtraTabs"
            :key="key"
            type="button"
            class="min-h-10 rounded-lg border border-n-strong bg-n-solid-1 px-3 text-xs focus-visible:ring-2 focus-visible:ring-n-brand"
            :aria-pressed="tab === key"
            @click="selectWorkspaceTab(key)"
          >
            {{ workspaceLabels[key] }}
          </button>
        </div>
        <div
          v-if="pendingIncoming"
          data-pending-incoming
          class="flex shrink-0 flex-wrap items-center gap-3 border-b border-n-weak bg-n-amber-2 p-3 text-xs text-n-amber-11"
          role="status"
        >
          <span class="min-w-0 flex-1">
            {{ t('SOFTPHONE.CENTRAL.STATES.incoming') }} ·
            {{ sip.remoteNumber.value }}.
            {{
              closing.unverified.value
                ? t('JRC_CONTACT_CENTER.COMMON.ERROR')
                : t('SOFTPHONE.INBOX.QUALIFICATION_PENDING')
            }}
          </span>
          <button
            type="button"
            class="rounded-md bg-n-ruby-9 px-4 py-2 font-semibold text-white"
            @click="rejectPendingIncoming"
          >
            {{ t('SOFTPHONE.CENTRAL.REJECT') }}
          </button>
        </div>
        <div
          v-show="voiceView && tab === 'CONVERSATION'"
          class="min-h-0 flex-1 overflow-y-auto"
          data-central-voice
        >
          <div
            v-if="globalVoiceShell"
            data-voice-script
            class="border-b border-n-weak"
          >
            <VoiceCallSummary
              :call="call"
              :customer="callDetails?.customer"
              :customer-status="callDetails?.customerStatus || ''"
              :elapsed="duration"
            />
            <p
              v-if="contact?.blocked"
              role="alert"
              class="m-3 rounded-lg border border-n-ruby-6 bg-n-ruby-2 p-3 text-sm text-n-ruby-11"
            >
              {{ t('VOICE_V4.BLOCKED_CONTACT') }}
            </p>
            <InboxContextContent
              tab="SCRIPT"
              :script-reply="scriptReply"
              @replies="openQuick('REPLIES')"
            />
          </div>
          <InboxVoicePanel
            v-if="softphoneAccess || isVoice"
            ref="voicePanel"
            :account-id="accountId"
            :allowed="softphoneAccess && (!isVoice || canOperate)"
            :capabilities="context?.provider?.capabilities || {}"
            :qualification-pending="
              Boolean(closing.pending.value || closing.pendingAttendance.value)
            "
            :qualification-unverified="closing.unverified.value"
            :native-call-id="isVoice ? currentCallId : null"
            :call-record="isVoice ? call || null : null"
            :customer="
              isVoice && !callDetails?.customer?.ambiguous
                ? contact || callDetails?.customer?.contacts?.[0] || null
                : null
            "
            :ambiguous="isVoice && Boolean(callDetails?.customer?.ambiguous)"
            :session-view="phoneOpen"
            :elapsed="isVoice ? duration : ''"
            :show-controls="!globalVoiceShell"
            :notes-only="globalVoiceShell"
            :draft-user-id="Number(currentUserId) || null"
            @open="openPhone"
            @ended="
              closing.load();
              emit('refresh');
            "
            @updated="updateCall"
          />
        </div>
        <template v-if="isVoice">
          <div
            v-show="['CASES', 'TASKS', 'HISTORY'].includes(tab)"
            class="min-h-0 flex-1 overflow-y-auto"
          >
            <InboxContextContent
              v-if="
                (tab === 'CASES' && cases.length) ||
                (tab === 'TASKS' && crm?.timeline?.length)
              "
              :tab="tab"
              :crm="crm"
              :cases="cases"
            />
            <p
              v-if="voiceError"
              role="alert"
              class="p-4 text-xs text-n-ruby-11"
            >
              {{ t('JRC_CONTACT_CENTER.COMMON.ERROR') }}
            </p>
            <CallWorkspace
              v-else-if="context"
              ref="callWorkspace"
              :key="`${accountId}-${currentCallId}`"
              :account-id="accountId"
              :call-id="currentCallId"
              :context="context"
              compact
              :section="voiceSection"
              class="!rounded-none !border-0 !bg-transparent !shadow-none"
              @loaded="loaded"
              @created="emit('refresh')"
            />
            <div v-else class="flex justify-center py-12">
              <Spinner />
            </div>
          </div>
        </template>
        <div
          v-else
          v-show="!voiceView && tab === 'CONVERSATION'"
          class="flex min-h-0 flex-1 flex-col"
        >
          <InboxOriginLabel
            v-if="ready && originInbox"
            :inbox="originInbox"
            :now="now"
            class="shrink-0 border-b border-n-weak bg-n-slate-2 px-3 text-n-slate-12"
            :class="compactWorkspace ? 'py-1' : 'py-2'"
          />
          <RouterView
            v-if="ready"
            :key="`${accountId}-${currentConversationId}`"
            embedded
          />
          <div v-else class="grid flex-1 place-items-center">
            <Spinner />
          </div>
          <InboxOriginLabel
            v-if="ready && originInbox"
            :inbox="originInbox"
            :now="now"
            reply
            class="shrink-0 border-t border-n-weak bg-n-slate-2 px-3 text-n-slate-12"
            :class="compactWorkspace ? 'py-1' : 'py-2'"
          />
        </div>
        <div
          v-if="supportsClosing && tab === 'CLOSING'"
          class="min-h-0 flex-1 overflow-y-auto p-4"
        >
          <div
            v-if="closingError || closingBlocked"
            role="alert"
            class="mb-3 rounded-md bg-n-ruby-2 p-3 text-sm text-n-ruby-11"
          >
            {{
              closingBlocked
                ? t('JRC_CONTACT_CENTER.ACW_OPERATION.SELECTION_BLOCKED')
                : closingWriteErrorMessage
            }}
          </div>
          <QualificationDraftReview
            v-if="closingDraftConflict"
            :current="closingRemoteDraft"
            :busy="closingSaving || closing.loading.value"
            :can-use-remote="closingCanUseRemoteDraft"
            :can-reapply="closingCanReapplyDraft"
            @reload="closing.load()"
            @use-remote="closing.draft.useRemote()"
            @reapply="closing.draft.reapply()"
          />
          <div class="flex min-w-0 flex-col gap-4">
            <section
              v-if="closingPending || closingDraftConflict"
              class="rounded-xl border border-n-weak bg-n-solid-1 p-4"
            >
              <div
                v-if="closingPending"
                :class="
                  acwOverdue
                    ? 'bg-n-ruby-2 text-n-ruby-11'
                    : 'bg-n-blue-2 text-n-blue-11'
                "
                class="mb-4 flex flex-wrap items-center justify-between gap-2 rounded-lg p-3"
              >
                <span class="text-sm font-semibold">{{
                  acwOverdue
                    ? t('JRC_CONTACT_CENTER.ACW_OPERATION.OVERDUE')
                    : t('JRC_CONTACT_CENTER.INBOX_360.ACW')
                }}</span>
                <span class="text-2xl font-bold tabular-nums">{{
                  formatSeconds(acwElapsedSeconds)
                }}</span>
                <span class="w-full text-xs">{{
                  t('JRC_CONTACT_CENTER.ACW_OPERATION.APPLIED_LIMIT', {
                    time: formatSeconds(acwLimitSeconds),
                  })
                }}</span>
                <progress
                  class="h-2 w-full appearance-none [&::-webkit-progress-bar]:bg-n-slate-5"
                  :class="
                    acwOverdue
                      ? 'accent-n-ruby-9 [&::-webkit-progress-value]:bg-n-ruby-9 [&::-moz-progress-bar]:bg-n-ruby-9'
                      : 'accent-n-blue-9 [&::-webkit-progress-value]:bg-n-blue-9 [&::-moz-progress-bar]:bg-n-blue-9'
                  "
                  data-acw-deadline-progress
                  :aria-label="t('JRC_CONTACT_CENTER.INBOX_360.ACW')"
                  :value="Math.min(acwElapsedSeconds, acwLimitSeconds)"
                  :max="acwLimitSeconds"
                />
              </div>
              <h3 class="m-0 text-sm font-semibold text-n-slate-12">
                {{ t('JRC_CONTACT_CENTER.INBOX_360.CLOSING_TITLE') }}
              </h3>
              <p class="mt-1 text-xs text-n-slate-10">
                {{ t('JRC_CONTACT_CENTER.INBOX_360.CLOSING_HISTORY') }}
              </p>
              <PendingQualificationForm
                v-model:reason="closingReason"
                v-model:result="closingResult"
                v-model:note="closingNote"
                :disabled="closingSaving || !canOperate || !closingPending"
                :conflict="closingDraftConflict"
                :can-save="closingCanSaveDraft"
                :saved="closingDraftSaved && Boolean(closingPending)"
                :forms-present="closing.forms.present.value"
                :form-reason-codes="closing.forms.reasonCodes.value"
                :reason-options="closing.forms.reasonOptions.value"
                :reason-required="closing.forms.reasonRequired.value"
                :reason-revision="closing.forms.reasonRevision.value"
                :reason-confirmation="closing.confirmation.value"
                :confirmation-scope="closing.confirmationScope.value"
                :can-confirm-reason="closing.canConfirmReason.value"
                :confirmation-busy="closingSaving"
                :confirmation-error="closing.error.value"
                :selected-form="closing.forms.selected.value"
                :form-values="closing.forms.values.value"
                :form-loading="closing.forms.loading.value"
                :form-error="closing.forms.error.value"
                :form-ready="closing.forms.ready.value"
                @confirm-reason="closing.confirmReason"
                @update-form-values="closing.forms.update"
                @reload-form="closing.forms.load"
                @save="closing.saveDraft()"
                @complete="finishClosing"
              />
              <EndingAttemptHistory
                v-if="isVoice && closingPending"
                :key="`${accountId}:${closingPending.id}`"
                :account-id="accountId"
                :qualification-id="closingPending.id"
                :authority-key="closingAuthorityKey"
              />
            </section>
            <p
              v-else-if="!closingRecords.some(record => record.completed_at)"
              class="text-sm text-n-slate-11"
            >
              {{ t('JRC_CONTACT_CENTER.ACW_OPERATION.AWAITING_TERMINAL') }}
            </p>
            <QualificationHistory
              :records="closingRecords"
              :account-id="accountId"
              :authority-key="closingAuthorityKey"
            />
          </div>
        </div>
        <QualificationHistory
          v-if="tab === 'HISTORY' && supportsClosing"
          class="p-4"
          :records="closingRecords"
          :account-id="accountId"
          :authority-key="closingAuthorityKey"
        />
        <InboxContextContent
          v-if="
            tab !== 'CONVERSATION' &&
            tab !== 'CLOSING' &&
            tab !== 'OVERVIEW' &&
            !CONVERSATION_TOOL_KEYS.has(tab) &&
            !(isVoice && ['CASES', 'TASKS'].includes(tab))
          "
          :tab="tab"
          :crm="crm"
          :contact="contact"
          :company="company"
          :cases="cases"
          :script-reply="scriptReply"
          @replies="openQuick('REPLIES')"
        />
        <InboxCustomerOverview
          v-if="tab === 'OVERVIEW' && ready && hasSelection && contactId"
          :key="`${accountId}:${currentUserId}:${contactId}`"
          :account-id="accountId"
          :contact-id="contactId"
          :contact="contact"
          :enabled="features.master"
          :crm="crm"
          :crm-enabled="features.crm"
          :conversation-id="currentConversationId"
        />
        <InboxConversationTools
          v-if="nativeToolsReady && CONVERSATION_TOOL_KEYS.has(tab)"
          :key="`${accountId}:${currentUserId}:${currentConversationId}`"
          :account-id="accountId"
          :conversation-id="currentConversationId"
          :tool="tab"
        />
        <footer
          v-if="isVoice && hasSelection && !globalVoiceShell"
          class="flex shrink-0 items-center gap-3 border-t border-n-weak px-4 py-3 text-[11px]"
        >
          <button
            type="button"
            class="shrink-0 whitespace-nowrap text-n-brand"
            @click="
              tab = 'CASES';
              voiceSection = 'case';
            "
          >
            {{ t('JRC_CONTACT_CENTER.INBOX_360.FINALIZE') }}
          </button>
          <button
            type="button"
            class="shrink-0 whitespace-nowrap text-n-brand"
            @click="
              tab = 'TASKS';
              voiceSection = 'callback';
            "
          >
            {{ t('JRC_CONTACT_CENTER.INBOX_360.CALLBACK') }}
          </button>
          <span class="ml-auto text-n-slate-10">
            {{ t('JRC_CONTACT_CENTER.INBOX_360.SURVEY_RULES') }}
          </span>
        </footer>
      </main>
      <aside
        ref="customerElement"
        class="h-full min-h-0 w-60 shrink-0 overflow-y-auto 2xl:w-[280px]"
        :class="customerColumnVisible ? 'block' : 'hidden'"
        data-testid="customer-column"
      >
        <InboxCustomerPanel
          v-bind="customerProps"
          :key="`${accountId}-${identity.contactId}`"
          @show-tab="showTab"
          @more="detailsDialog.open()"
          @create-lead="openContactLead"
        />
      </aside>
    </div>
    <Dialog
      ref="voicePolicyDialog"
      :title="t('VOICE_V4.VOICE_SETTINGS')"
      :show-confirm-button="false"
      :show-cancel-button="false"
      show-close-button
    >
      <AcwPolicyEditor
        v-if="context?.capabilities?.configure === true"
        :account-id="accountId"
      />
    </Dialog>
    <Dialog
      ref="pauseDialog"
      :title="t('JRC_CONTACT_CENTER.INBOX_360.PAUSE')"
      :show-confirm-button="false"
      show-close-button
      width="3xl"
    >
      <AgentStatePanel
        v-if="context"
        compact
        :account-id="accountId"
        :can-operate="canOperate"
        @state-change="agent = $event"
      />
    </Dialog>
    <Dialog
      ref="customerDialog"
      :show-confirm-button="false"
      :show-cancel-button="false"
      width="sm"
    >
      <div class="max-h-[calc(100dvh-6rem)] overflow-y-auto">
        <InboxCustomerPanel
          v-bind="customerProps"
          closable
          @close="customerDialog.close()"
          @show-tab="showTab"
          @more="detailsDialog.open()"
          @create-lead="
            customerDialog.close();
            openContactLead();
          "
        />
      </div>
    </Dialog>
    <LeadCreateModal
      v-if="activeLead && leadContact"
      :contact="leadContact"
      :source="channelKey"
      @close="activeLead = false"
      @created="activeLead = false"
    />
    <Dialog
      ref="detailsDialog"
      :title="t('JRC_CONTACT_CENTER.INBOX_360.MORE')"
      :show-confirm-button="false"
      show-close-button
      width="lg"
    >
      <div class="flex max-h-[70vh] min-w-0 overflow-y-auto">
        <ConversationSidebar
          v-if="nativeConversationReady"
          :current-chat="selectedChat"
        />
        <InboxContextContent
          v-else
          tab="CUSTOMER_DATA"
          :contact="contact"
          :company="company"
        />
      </div>
    </Dialog>
    <InboxQuickActions
      ref="quickActions"
      :account-id="accountId"
      :conversation-id="currentConversationId"
      :call-id="currentCallId"
      :categories="categories"
      @insert="insertReply"
      @qualify="qualify"
      @labels-updated="
        store.dispatch('conversationLabels/setConversationLabel', $event)
      "
    />
  </section>
</template>
