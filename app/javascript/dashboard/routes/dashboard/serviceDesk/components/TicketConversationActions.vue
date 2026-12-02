<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { usePolicy } from 'dashboard/composables/usePolicy';
import { CHANNEL_TYPES, getInboxChannelKey } from 'dashboard/helper/inbox';
import Button from 'dashboard/components-next/button/Button.vue';
import {
  fetchContactableInboxes,
  mergeInboxDetails,
} from 'dashboard/components-next/NewConversation/helpers/composeConversationHelper';
import { useServiceDesk } from '../composables/useServiceDesk';

const props = defineProps({
  ticket: { type: Object, required: true },
  conversations: { type: Array, default: () => [] },
  selectedConversation: { type: Object, default: null },
  focusRequest: { type: Number, default: 0 },
  disabled: Boolean,
});
const { t } = useI18n();
const router = useRouter();
const store = useStore();
const session = useServiceDesk();
const { checkPermissions } = usePolicy();
const inboxRecords = useMapGetter('inboxes/getInboxes');
const panel = ref(null);
const contactableInboxes = ref([]);
const loading = ref(false);
const opening = ref(false);
const lookupFailed = ref(false);
let active = true;
onBeforeUnmount(() => {
  active = false;
});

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
const inboxes = computed(() =>
  mergeInboxDetails(contactableInboxes.value, inboxRecords.value)
);
const destination = channel => {
  const requester = props.ticket.requester;
  const address =
    channel === CHANNEL_TYPES.EMAIL
      ? requester?.email
      : requester?.phone_number;
  if (!address) return null;

  const available = inboxes.value.filter(
    inbox => getInboxChannelKey(inbox) === channel
  );
  const selected = props.selectedConversation;
  const linked = [selected, ...props.conversations].find(
    link =>
      link?.customer_recipient &&
      link.channel === channel &&
      available.some(inbox => String(inbox.id) === link.inbox_id)
  );
  const inbox = linked
    ? available.find(row => String(row.id) === linked.inbox_id)
    : available[0];
  return inbox ? { inbox, linked } : null;
};
const whatsapp = computed(() => destination(CHANNEL_TYPES.WHATSAPP));
const email = computed(() => destination(CHANNEL_TYPES.EMAIL));

watch(
  [canConverse, () => session.state.context, () => props.ticket.requester?.id],
  async ([allowed, , contactId], _previous, onCleanup) => {
    let current = true;
    onCleanup(() => {
      current = false;
    });
    contactableInboxes.value = [];
    lookupFailed.value = false;
    loading.value = allowed;
    if (!allowed) return;

    try {
      const result = await fetchContactableInboxes(contactId);
      if (current) contactableInboxes.value = result;
    } catch {
      if (current) lookupFailed.value = true;
    } finally {
      if (current) loading.value = false;
    }
  },
  { immediate: true }
);

const open = async (target, channel) => {
  if (!target || !canConverse.value || props.disabled || opening.value) return;
  const context = session.state.context;
  const ticket = props.ticket;
  const requesterId = ticket.requester.id;
  const sameTicket = () =>
    active &&
    context === session.state.context &&
    ticket.id === props.ticket.id &&
    requesterId === props.ticket.requester?.id;
  opening.value = true;
  try {
    const result = await store.dispatch('contactConversations/create', {
      params: {
        contactId: requesterId,
        inboxId: target.inbox.id,
        serviceDeskTicketId: ticket.id,
        serviceDeskConversationId: target.linked?.id,
        serviceDeskOpen: true,
        mailSubject:
          channel === CHANNEL_TYPES.EMAIL
            ? ticket.title?.replace(/\s+/g, ' ').trim()
            : undefined,
      },
    });
    if (
      !result ||
      !canConverse.value ||
      !sameTicket() ||
      String(result.account_id) !== ticket.account_id ||
      !/^[1-9]\d*$/.test(String(result.id))
    )
      return;

    await router.push({
      name: 'inbox_conversation',
      params: { accountId: ticket.account_id, conversation_id: result.id },
    });
  } catch {
    if (sameTicket())
      useAlert(t('COMPOSE_NEW_CONVERSATION.FORM.ERROR_MESSAGE'));
  } finally {
    opening.value = false;
  }
};

watch(
  [() => props.focusRequest, panel],
  ([request, element]) => {
    if (request && element) element.focus();
  },
  { flush: 'post' }
);
</script>

<template>
  <section
    v-if="canConverse"
    ref="panel"
    tabindex="-1"
    class="scroll-mt-4 flex flex-wrap items-center gap-2 outline-none focus-visible:ring-2 focus-visible:ring-n-brand"
    :aria-label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.reply')"
    :aria-busy="loading || opening"
  >
    <Button
      v-if="whatsapp"
      size="sm"
      icon="i-lucide-message-circle"
      variant="outline"
      :label="t('JRC_SERVICE_DESK.NATIVE.open_conversation')"
      :disabled="disabled || opening"
      @click="open(whatsapp, CHANNEL_TYPES.WHATSAPP)"
    />
    <Button
      v-if="email"
      size="sm"
      icon="i-lucide-mail"
      variant="outline"
      :label="t('CONTACTS_LAYOUT.CARD.EMAIL_ACTION')"
      :disabled="disabled || opening"
      @click="open(email, CHANNEL_TYPES.EMAIL)"
    />
    <p v-if="!loading && !whatsapp && !email" class="text-sm text-n-slate-11">
      {{
        t(
          lookupFailed
            ? 'COMPOSE_NEW_CONVERSATION.FORM.ERROR_MESSAGE'
            : 'COMPOSE_NEW_CONVERSATION.FORM.NO_INBOX_ALERT'
        )
      }}
    </p>
  </section>
</template>
