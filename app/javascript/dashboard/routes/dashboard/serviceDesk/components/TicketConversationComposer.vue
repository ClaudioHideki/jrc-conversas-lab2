<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import ComposeConversation from 'dashboard/components-next/NewConversation/ComposeConversation.vue';
import { useStore } from 'dashboard/composables/store';
import { usePolicy } from 'dashboard/composables/usePolicy';
import { CHANNEL_TYPES, getInboxChannelKey } from 'dashboard/helper/inbox';
import { useServiceDesk } from '../composables/useServiceDesk';

const props = defineProps({
  ticket: { type: Object, required: true },
  conversation: { type: Object, default: null },
  focusRequest: { type: Number, default: 0 },
  disabled: Boolean,
});
const emit = defineEmits(['submitted']);
const { t } = useI18n();
const store = useStore();
const session = useServiceDesk();
const { checkPermissions } = usePolicy();
const panel = ref(null);
const canConverse = computed(
  () =>
    session.state.status === 'ready' &&
    session.state.context?.account_id === props.ticket.account_id &&
    props.ticket.permissions?.view_conversations &&
    props.ticket.permissions?.link_conversation &&
    !!props.ticket.requester?.id &&
    checkPermissions([
      'administrator',
      'agent',
      'conversation_manage',
      'conversation_unassigned_manage',
      'conversation_participating_manage',
    ])
);
const customerInbox = inbox => {
  const channel = getInboxChannelKey(inbox);
  const requester = props.ticket.requester;
  return (
    (channel === CHANNEL_TYPES.WHATSAPP && !!requester?.phone_number) ||
    (channel === CHANNEL_TYPES.EMAIL && !!requester?.email)
  );
};
const submit = ({ payload, isFromWhatsApp }) => {
  if (!canConverse.value || props.disabled) return null;
  const linked = props.conversation;
  return store.dispatch('contactConversations/create', {
    params: {
      ...payload,
      serviceDeskTicketId: props.ticket.id,
      serviceDeskConversationId:
        linked?.inbox_id === String(payload.inboxId) ? linked.id : undefined,
    },
    isFromWhatsApp,
  });
};
watch(
  [() => props.focusRequest, panel],
  ([request, element]) => {
    if (!request || !element) return;
    const editor = element.querySelector('[contenteditable="true"]');
    (editor || element).focus();
  },
  { flush: 'post' }
);
</script>

<template>
  <section
    v-if="canConverse"
    ref="panel"
    tabindex="-1"
    class="scroll-mt-4 grid min-w-0 gap-2 outline-none focus-visible:ring-2 focus-visible:ring-n-brand"
    :aria-label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.reply')"
  >
    <ComposeConversation
      :key="`${ticket.account_id}:${ticket.id}:${ticket.requester.id}`"
      :contact-id="ticket.requester.id"
      :inline-contact="ticket.requester"
      :linked-conversation="conversation"
      :inbox-filter="customerInbox"
      :disabled="disabled"
      :submit-handler="submit"
      @submitted="emit('submitted', $event)"
    />
  </section>
</template>
