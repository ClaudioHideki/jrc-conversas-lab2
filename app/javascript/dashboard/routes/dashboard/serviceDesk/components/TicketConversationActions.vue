<script setup>
import { computed, nextTick, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { email as emailValidator } from '@vuelidate/validators';
import parsePhoneNumber from 'libphonenumber-js';
import ContactAPI from 'dashboard/api/contacts';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { CHANNEL_TYPES, INBOX_TYPES } from 'dashboard/helper/inbox';
import Button from 'dashboard/components-next/button/Button.vue';
import WhatsAppOptions from 'dashboard/components-next/NewConversation/components/WhatsAppOptions.vue';
import ContentTemplateSelector from 'dashboard/components-next/NewConversation/components/ContentTemplateSelector.vue';
import {
  fetchContactableInboxes,
  mergeInboxDetails,
} from 'dashboard/components-next/NewConversation/helpers/composeConversationHelper';
import InteractionComposer from './InteractionComposer.vue';
import ReplyIdentityPanel from './ReplyIdentityPanel.vue';
import { useServiceDesk } from '../composables/useServiceDesk';
import { validInteractionFiles } from '../helpers/detailExperience';

const props = defineProps({
  ticket: { type: Object, required: true },
  conversations: { type: Array, default: () => [] },
  focusRequest: { type: Number, default: 0 },
});
const emit = defineEmits(['sent', 'opened', 'updated', 'requesterUpdated']);
const { t } = useI18n();
const store = useStore();
const session = useServiceDesk();
const inboxRecords = useMapGetter('inboxes/getInboxes');
const panel = ref(null);
const fileInput = ref(null);
const contactableInboxes = ref([]);
const loading = ref(false);
const sending = ref(false);
const lookupFailed = ref(false);
const replyError = ref('');
const mode = ref('reply');
const noteOpened = ref(false);
const channel = ref(CHANNEL_TYPES.EMAIL);
const channelChosen = ref(false);
const selectedInboxes = ref({});
const body = ref('');
const files = ref([]);
const addressFormOpen = ref(false);
const addressInput = ref(null);
const addressDraft = ref('');
const addressError = ref('');
const savingAddress = ref(false);
const savedAddresses = ref({});
const contactFields = {
  [CHANNEL_TYPES.EMAIL]: {
    name: 'email',
    type: 'email',
    translation: 'CONTACT_FORM.FORM.EMAIL_ADDRESS',
    conflict: 'contact_email_already_set',
  },
  [CHANNEL_TYPES.WHATSAPP]: {
    name: 'phone_number',
    type: 'tel',
    translation: 'CONTACT_FORM.FORM.PHONE_NUMBER',
    conflict: 'contact_phone_already_set',
  },
};
let active = true;
onBeforeUnmount(() => {
  active = false;
});

const canView = computed(
  () =>
    session.state.status === 'ready' &&
    session.state.context?.account_id === props.ticket.account_id &&
    props.ticket.permissions?.view_conversations
);
const requester = computed(() => props.ticket.requester);
const contactField = computed(() => contactFields[channel.value]);
const addressFor = key => {
  const { name } = contactFields[key];
  return requester.value?.[name] || savedAddresses.value[name];
};
const address = computed(() => addressFor(channel.value));
const missingAddress = computed(() => !!requester.value?.id && !address.value);
const inboxes = computed(() =>
  mergeInboxDetails(contactableInboxes.value, inboxRecords.value)
);
const destinations = key => {
  if (!addressFor(key)) return [];

  const links = props.conversations.filter(
    link => link.customer_recipient && link.channel === key
  );
  return inboxes.value
    .filter(inbox => inbox.serviceDeskReplyChannel === key)
    .flatMap(inbox => {
      const linked = links.find(link => String(inbox.id) === link.inbox_id);
      return linked || props.ticket.permissions.link_conversation
        ? [{ inbox, linked }]
        : [];
    });
};
const email = computed(() => destinations(CHANNEL_TYPES.EMAIL));
const whatsapp = computed(() => destinations(CHANNEL_TYPES.WHATSAPP));
const availableDestinations = computed(() =>
  channel.value === CHANNEL_TYPES.EMAIL ? email.value : whatsapp.value
);
const target = computed(() => {
  const available = availableDestinations.value;
  const selected = selectedInboxes.value[channel.value];
  if (selected)
    return available.find(({ inbox }) => String(inbox.id) === selected);
  if (available.length === 1) return available[0];

  const linked = available.filter(destination => destination.linked);
  return linked.length === 1 ? linked[0] : undefined;
});
const showInboxSelect = computed(
  () =>
    availableDestinations.value.length > 1 ||
    (availableDestinations.value.length === 1 && !target.value)
);
const inboxSelection = computed({
  get: () => (target.value ? String(target.value.inbox.id) : ''),
  set: id => {
    selectedInboxes.value[channel.value] = id;
    replyError.value = '';
  },
});
const templateRequired = computed(() => {
  if (
    channel.value !== CHANNEL_TYPES.WHATSAPP ||
    target.value?.linked?.can_reply
  )
    return false;
  const kind = target.value?.inbox?.channelType;
  return kind === INBOX_TYPES.WHATSAPP || kind === INBOX_TYPES.TWILIO;
});
const filesValid = computed(() => validInteractionFiles(files.value));
const canSendMessage = computed(
  () => !!(body.value.trim() || files.value.length) && filesValid.value
);
const clearFiles = () => {
  files.value = [];
  if (fileInput.value) fileInput.value.value = '';
};
const unavailable = computed(() => {
  if (!address.value) return 'JRC_SERVICE_DESK.R2.reasons.recipient_missing';
  if (lookupFailed.value) return 'JRC_SERVICE_DESK.R2.unavailable';
  if (availableDestinations.value.length)
    return 'NEW_CONVERSATION.FORM.INBOX.ERROR';
  return 'COMPOSE_NEW_CONVERSATION.FORM.NO_INBOX_ALERT';
});
const replyErrorKey = (error, inbox) => {
  const response = error.response || error.cause?.response;
  switch (response?.data?.code) {
    case 'reply_channel_unavailable':
      return 'JRC_SERVICE_DESK.R2.reasons.channel_unavailable';
    case 'reply_recipient_missing':
      return 'JRC_SERVICE_DESK.R2.reasons.recipient_missing';
    case 'reply_recipient_ambiguous':
      return 'JRC_SERVICE_DESK.R2.reasons.recipient_ambiguous';
    case 'reply_identity_unconfirmed':
      return 'JRC_SERVICE_DESK.REPLY_IDENTITY.unconfirmed';
    case 'reply_conversation_unconfirmed':
      return 'JRC_SERVICE_DESK.R2.reasons.conversation_unconfirmed';
    case 'reply_window_closed':
      return [INBOX_TYPES.WHATSAPP, INBOX_TYPES.TWILIO].includes(
        inbox.channelType
      )
        ? 'CONVERSATION.FOOTER.MESSAGING_RESTRICTED_WHATSAPP'
        : 'CONVERSATION.FOOTER.MESSAGING_RESTRICTED';
    default:
      return [401, 403].includes(response?.status)
        ? 'JRC_SERVICE_DESK.R2.reasons.conversation_denied'
        : 'COMPOSE_NEW_CONVERSATION.FORM.ERROR_MESSAGE';
  }
};

const closeAddressForm = () => {
  addressFormOpen.value = false;
  addressDraft.value = '';
  addressError.value = '';
};
const openAddressForm = async () => {
  addressFormOpen.value = true;
  await nextTick();
  addressInput.value?.focus();
};
const normalizedAddress = field => {
  const draft = addressDraft.value.trim();
  if (!draft) return '';
  if (field.type === 'email')
    return emailValidator.$validator(draft) ? draft.toLowerCase() : '';

  const phone = parsePhoneNumber(draft, 'BR');
  return phone?.isValid() ? phone.number : '';
};
const saveAddress = async () => {
  if (!canView.value || !missingAddress.value || savingAddress.value) return;

  const field = contactField.value;
  const value = normalizedAddress(field);
  if (!value) {
    addressError.value = `${field.translation}.ERROR`;
    return;
  }

  const context = session.state.context;
  const ticketId = props.ticket.id;
  const requesterId = requester.value.id;
  const isCurrent = () =>
    active &&
    canView.value &&
    context === session.state.context &&
    ticketId === props.ticket.id &&
    requesterId === requester.value?.id;
  savingAddress.value = true;
  addressError.value = '';
  try {
    const { data } = await ContactAPI.update(requesterId, {
      [`${field.name}_if_missing`]: value,
    });
    if (!isCurrent()) return;
    const contact = data?.payload;
    if (
      String(contact?.id) !== String(requesterId) ||
      contact[field.name] !== value
    )
      throw new Error('Unexpected requester');

    savedAddresses.value[field.name] = value;
    closeAddressForm();
    emit('requesterUpdated');
  } catch (error) {
    if (!isCurrent()) return;
    const { status, data } = error.response || {};
    if (status === 409 && data?.code === field.conflict) {
      emit('requesterUpdated');
    }
    addressError.value = data?.attributes?.includes(field.name)
      ? `${field.translation}.DUPLICATE`
      : 'CONTACTS_LAYOUT.CARD.EDIT_DETAILS_FORM.ERROR_MESSAGE';
  } finally {
    if (isCurrent()) savingAddress.value = false;
  }
};

watch(
  [
    canView,
    () => session.state.context,
    () => props.ticket.id,
    () => requester.value?.id,
  ],
  () => {
    closeAddressForm();
    savingAddress.value = false;
    savedAddresses.value = {};
    selectedInboxes.value = {};
    replyError.value = '';
  }
);
watch(channel, closeAddressForm);
watch(address, value => {
  if (value) closeAddressForm();
});
watch(
  [() => requester.value?.phone_number, () => requester.value?.email],
  ([phone, nativeEmail]) => {
    if (phone) delete savedAddresses.value.phone_number;
    if (nativeEmail) delete savedAddresses.value.email;
  }
);
watch(
  [
    canView,
    () => session.state.context,
    () => requester.value?.id,
    () => addressFor(CHANNEL_TYPES.WHATSAPP),
    () => addressFor(CHANNEL_TYPES.EMAIL),
  ],
  async ([allowed, , contactId], _previous, onCleanup) => {
    let current = true;
    onCleanup(() => {
      current = false;
    });
    contactableInboxes.value = [];
    lookupFailed.value = false;
    loading.value = !!(allowed && contactId);
    if (!loading.value) return;

    try {
      const result = await fetchContactableInboxes(contactId, {
        serviceDeskReply: true,
      });
      if (current) contactableInboxes.value = result;
    } catch {
      if (current) lookupFailed.value = true;
    } finally {
      if (current) loading.value = false;
    }
  },
  { immediate: true }
);
watch([email, whatsapp], ([emailTarget, whatsappTarget]) => {
  if (!channelChosen.value && !emailTarget.length && whatsappTarget.length)
    channel.value = CHANNEL_TYPES.WHATSAPP;
});

const send = async (template = null, { openOnly = false } = {}) => {
  if (!canView.value || !target.value || sending.value) return;
  if (
    !openOnly &&
    !template &&
    (templateRequired.value || !canSendMessage.value)
  )
    return;

  const context = session.state.context;
  const ticket = props.ticket;
  const requesterId = requester.value.id;
  const { inbox, linked } = target.value;
  const isCurrent = () =>
    active &&
    canView.value &&
    context === session.state.context &&
    ticket.id === props.ticket.id &&
    requesterId === requester.value?.id;
  sending.value = true;
  replyError.value = '';
  try {
    const result = await store.dispatch('contactConversations/create', {
      params: {
        contactId: requesterId,
        inboxId: inbox.id,
        serviceDeskTicketId: ticket.id,
        serviceDeskConversationId: linked?.id,
        mailSubject:
          channel.value === CHANNEL_TYPES.EMAIL
            ? ticket.title?.replace(/\s+/g, ' ').trim()
            : undefined,
        ...(openOnly
          ? { serviceDeskOpen: true }
          : {
              message: template
                ? {
                    content: template.message,
                    template_params: template.templateParams,
                  }
                : { content: body.value.trim() },
              files: template ? [] : files.value,
            }),
      },
      isFromWhatsApp: !!template,
    });
    if (!isCurrent()) return;
    if (String(result?.account_id) !== ticket.account_id)
      throw new Error('Unexpected account');
    if (openOnly) {
      emit('opened');
      return;
    }
    body.value = '';
    clearFiles();
    emit('sent');
  } catch (error) {
    if (isCurrent()) replyError.value = replyErrorKey(error, inbox);
  } finally {
    sending.value = false;
  }
};
const openConversation = () => send(null, { openOnly: true });

watch(
  [() => props.focusRequest, panel],
  async ([request, element]) => {
    if (!request || !element) return;
    mode.value = 'reply';
    await nextTick();
    if (panel.value === element)
      (element.querySelector('textarea') || element).focus();
  },
  { flush: 'post' }
);
</script>

<template>
  <section
    v-if="canView"
    ref="panel"
    tabindex="-1"
    class="scroll-mt-4 grid gap-3 rounded-xl border border-n-weak bg-n-solid-1 p-3 outline-none"
    :aria-label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.reply')"
  >
    <div class="flex flex-wrap gap-2 border-b border-n-weak pb-2">
      <Button
        type="button"
        size="sm"
        :variant="mode === 'reply' ? 'faded' : 'ghost'"
        :aria-pressed="mode === 'reply'"
        :disabled="sending"
        :label="t('JRC_SERVICE_DESK.DETAIL_REVIEW.customer_response')"
        @click="mode = 'reply'"
      />
      <Button
        v-if="ticket.permissions.add_note"
        type="button"
        size="sm"
        icon="i-lucide-lock"
        :variant="mode === 'note' ? 'faded' : 'ghost'"
        :aria-pressed="mode === 'note'"
        :disabled="sending"
        :label="t('JRC_SERVICE_DESK.FIELDS.note')"
        @click="
          mode = 'note';
          noteOpened = true;
        "
      />
    </div>
    <form v-if="mode === 'reply'" class="grid gap-2" @submit.prevent="send()">
      <textarea
        v-if="!templateRequired"
        v-model="body"
        rows="3"
        maxlength="50000"
        :disabled="sending"
        :aria-label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.message')"
        :placeholder="
          t('COMPOSE_NEW_CONVERSATION.FORM.MESSAGE_EDITOR.PLACEHOLDER')
        "
        class="w-full resize-y rounded-lg border border-n-weak bg-n-solid-1 p-3 text-sm text-n-slate-12"
      />
      <div class="flex flex-wrap items-center gap-2">
        <select
          v-model="channel"
          :disabled="sending || savingAddress"
          :aria-label="t('JRC_HOME.COMPOSE.CHANNEL')"
          class="rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2 text-sm"
          @change="
            channelChosen = true;
            replyError = '';
          "
        >
          <option :value="CHANNEL_TYPES.EMAIL">
            {{ t('JRC_SERVICE_DESK.COCKPIT.channels.email') }}
          </option>
          <option :value="CHANNEL_TYPES.WHATSAPP">
            {{ t('JRC_SERVICE_DESK.COCKPIT.channels.whatsapp') }}
          </option>
        </select>
        <label
          v-if="showInboxSelect"
          class="flex min-w-0 max-w-full items-center gap-2 text-xs"
        >
          <span class="font-medium text-n-slate-11">{{
            t('EMAIL_HEADER.FROM')
          }}</span>
          <select
            v-model="inboxSelection"
            :disabled="sending"
            :aria-label="t('NEW_CONVERSATION.FORM.INBOX.LABEL')"
            class="min-w-0 max-w-full rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2 text-sm"
          >
            <option value="" disabled>
              {{ t('NEW_CONVERSATION.FORM.INBOX.PLACEHOLDER') }}
            </option>
            <option
              v-for="{ inbox } in availableDestinations"
              :key="inbox.id"
              :value="String(inbox.id)"
            >
              {{ inbox.name }}
            </option>
          </select>
        </label>
        <label
          v-if="target && !templateRequired"
          class="inline-flex cursor-pointer items-center rounded-lg border border-n-weak px-2.5 py-2 hover:bg-n-alpha-2"
        >
          <span class="i-lucide-paperclip size-4" aria-hidden="true" />
          <input
            ref="fileInput"
            type="file"
            multiple
            :disabled="sending"
            :aria-label="t('JRC_SERVICE_DESK.TICKET.upload')"
            class="sr-only"
            @change="files = Array.from($event.target.files)"
          />
        </label>
        <dl
          v-if="address"
          class="flex min-w-0 flex-wrap gap-x-4 gap-y-1 text-xs"
        >
          <div
            v-if="!showInboxSelect && target?.inbox.name"
            class="flex min-w-0 gap-1"
          >
            <dt class="font-medium text-n-slate-11">
              {{ t('EMAIL_HEADER.FROM') }}
            </dt>
            <dd class="break-words text-n-slate-12">{{ target.inbox.name }}</dd>
          </div>
          <div class="flex min-w-0 gap-1">
            <dt class="font-medium text-n-slate-11">
              {{ t('EMAIL_HEADER.TO') }}
            </dt>
            <dd class="break-all text-n-slate-12">{{ address }}</dd>
          </div>
        </dl>
        <div class="ms-auto flex flex-wrap items-center gap-2">
          <Button
            v-if="target && !target.linked"
            type="button"
            size="sm"
            variant="faded"
            :label="t('JRC_SERVICE_DESK.NATIVE.open_conversation')"
            :disabled="sending"
            @click="openConversation"
          />
          <WhatsAppOptions
            v-if="
              templateRequired &&
              !sending &&
              target.inbox.channelType === INBOX_TYPES.WHATSAPP
            "
            :inbox-id="Number(target.inbox.id)"
            @send-message="send"
          />
          <ContentTemplateSelector
            v-else-if="templateRequired && !sending"
            :inbox-id="Number(target.inbox.id)"
            @send-message="send"
          />
          <Button
            v-else
            type="submit"
            size="sm"
            icon="i-lucide-send"
            :label="t('JRC_SERVICE_DESK.TICKET.send')"
            :disabled="sending || !target || !canSendMessage"
            :is-loading="sending"
          />
        </div>
      </div>
      <div v-if="!loading && !target" class="flex flex-wrap items-center gap-2">
        <p role="status" class="text-xs text-n-slate-11">
          {{ t(unavailable) }}
        </p>
        <Button
          v-if="missingAddress && !addressFormOpen"
          type="button"
          size="xs"
          variant="faded"
          icon="i-lucide-user-plus"
          :label="t('JRC_SERVICE_DESK.QUICK.new_requester')"
          @click="openAddressForm"
        />
      </div>
      <div
        v-if="files.length && !templateRequired"
        class="flex items-center gap-2 text-xs text-n-slate-11"
      >
        <span class="break-all">{{
          files.map(file => file.name).join(', ')
        }}</span>
        <Button
          type="button"
          size="xs"
          variant="ghost"
          :label="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.remove_selection')"
          :disabled="sending"
          @click="clearFiles"
        />
      </div>
      <p v-if="!filesValid" role="alert" class="text-xs text-n-ruby-11">
        {{ t('JRC_SERVICE_DESK.REDESIGN_DETAIL.invalid_files') }}
      </p>
      <p v-if="replyError" role="alert" class="text-xs text-n-ruby-11">
        {{ t(replyError) }}
      </p>
    </form>
    <form
      v-if="mode === 'reply' && missingAddress && addressFormOpen"
      class="grid gap-2 rounded-lg border border-n-weak bg-n-alpha-1 p-3"
      @submit.prevent="saveAddress"
    >
      <label class="grid gap-1 text-sm text-n-slate-12">
        <span
          >{{ t(`${contactField.translation}.LABEL`) }} ·
          {{ requester.name }}</span
        >
        <input
          ref="addressInput"
          v-model="addressDraft"
          :type="contactField.type"
          :autocomplete="contactField.type"
          required
          :maxlength="contactField.type === 'tel' ? 32 : 255"
          :aria-invalid="!!addressError"
          :disabled="savingAddress"
          class="w-full rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2"
          @input="addressError = ''"
        />
      </label>
      <p v-if="addressError" role="alert" class="text-xs text-n-ruby-11">
        {{ t(addressError) }}
      </p>
      <div class="flex flex-wrap justify-end gap-2">
        <Button
          type="button"
          size="sm"
          variant="ghost"
          :label="t('JRC_SERVICE_DESK.COMMON.cancel')"
          :disabled="savingAddress"
          @click="closeAddressForm"
        />
        <Button
          type="submit"
          size="sm"
          :label="t('JRC_SERVICE_DESK.COMMON.save')"
          :disabled="savingAddress || !addressDraft.trim()"
          :is-loading="savingAddress"
        />
      </div>
    </form>
    <p
      v-if="mode === 'reply' && target?.linked?.reply_identity_confirmed"
      role="status"
      class="text-xs text-n-teal-11"
    >
      {{ t('JRC_SERVICE_DESK.REPLY_IDENTITY.route_confirmed') }}
    </p>
    <ReplyIdentityPanel
      v-if="mode === 'reply' && ticket.permissions.manage_reply_identity"
      :ticket="ticket"
      :preferred-inbox-id="target?.inbox.id"
      @changed="
        replyError = '';
        emit('opened');
      "
    />
    <InteractionComposer
      v-if="noteOpened && ticket.permissions.add_note"
      v-show="mode === 'note'"
      :ticket="ticket"
      mode="internal"
      compact
      @updated="emit('updated', $event)"
    />
  </section>
</template>
