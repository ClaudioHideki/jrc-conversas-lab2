<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/serviceDeskCockpit';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  ticket: { type: Object, required: true },
  preferredInboxId: { type: [String, Number], default: '' },
});
const emit = defineEmits(['changed']);
const { t } = useI18n();
const open = ref(false);
const inboxes = ref([]);
const inbox = ref('');
const review = ref(null);
const choice = ref('');
const reason = ref('');
const loading = ref(false);
const saving = ref(false);
const error = ref('');
const refresh = ref(0);
const allowed = computed(
  () => props.ticket.permissions?.manage_reply_identity === true
);
const key = field => `JRC_SERVICE_DESK.REPLY_IDENTITY.${field}`;

watch(
  [open, allowed, () => props.ticket.account_id, () => props.ticket.id],
  async ([expanded, permitted, account, ticket], _, cleanup) => {
    const controller = new AbortController();
    cleanup(() => controller.abort());
    inboxes.value = [];
    inbox.value = '';
    if (!expanded || !permitted) return;

    error.value = '';
    try {
      const data = await API.replyIdentity(
        account,
        ticket,
        '',
        controller.signal
      );
      if (controller.signal.aborted) return;
      inboxes.value = data.inboxes;
      const preferred = String(props.preferredInboxId);
      if (inboxes.value.some(item => item.id === preferred))
        inbox.value = preferred;
      else if (inboxes.value.length === 1) inbox.value = inboxes.value[0].id;
    } catch {
      if (!controller.signal.aborted) error.value = 'unavailable';
    }
  }
);

let controller;
watch(
  [
    open,
    allowed,
    inbox,
    refresh,
    () => props.ticket.account_id,
    () => props.ticket.id,
  ],
  async ([expanded, permitted, selected, , account, ticket], _, cleanup) => {
    const request = new AbortController();
    controller = request;
    cleanup(() => request.abort());
    review.value = null;
    choice.value = '';
    reason.value = '';
    saving.value = false;
    loading.value = false;
    if (!expanded || !permitted || !selected) return;

    error.value = '';
    loading.value = true;
    try {
      const data = await API.replyIdentity(
        account,
        ticket,
        selected,
        request.signal
      );
      if (!request.signal.aborted) review.value = data;
    } catch {
      if (!request.signal.aborted) error.value = 'unavailable';
    } finally {
      if (!request.signal.aborted) loading.value = false;
    }
  }
);

const submit = async revoke => {
  if (
    saving.value ||
    !review.value ||
    !allowed.value ||
    reason.value.trim().length < 3
  )
    return;

  const { account_id: account, id: ticket } = props.ticket;
  const signal = controller.signal;
  const payload = { inbox_id: inbox.value, reason: reason.value.trim() };
  saving.value = true;
  error.value = '';
  try {
    if (revoke) {
      await API.revokeReplyIdentity(
        account,
        ticket,
        { ...payload, identity_id: review.value.identity.id },
        signal
      );
    } else {
      const [recipientId, conversationId] = choice.value.split(':');
      await API.confirmReplyIdentity(
        account,
        ticket,
        {
          ...payload,
          recipient_id: recipientId,
          conversation_id: conversationId || null,
        },
        signal
      );
    }
    if (!signal.aborted) {
      refresh.value += 1;
      emit('changed');
    }
  } catch (failure) {
    if (!signal.aborted) {
      error.value =
        failure.response?.status === 403 ? 'forbidden' : 'unconfirmed';
      saving.value = false;
    }
  }
};
</script>

<template>
  <details
    v-if="allowed"
    class="rounded-lg border border-n-weak bg-n-solid-1 p-3"
    @toggle="open = $event.target.open"
  >
    <summary class="cursor-pointer text-sm font-semibold text-n-blue-11">
      {{ t(key('title')) }}
    </summary>
    <div v-if="open" class="mt-3 grid gap-3 text-sm">
      <label class="grid gap-1">
        {{ t(key('inbox')) }}
        <select
          v-model="inbox"
          :disabled="saving"
          class="w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
        >
          <option value="">{{ t(key('choose_inbox')) }}</option>
          <option v-for="entry in inboxes" :key="entry.id" :value="entry.id">
            {{ entry.name }} ·
            {{ t(`JRC_SERVICE_DESK.COCKPIT.channels.${entry.channel}`) }}
          </option>
        </select>
      </label>
      <p v-if="loading" role="status">{{ t(key('loading')) }}</p>
      <p v-if="error" role="alert" class="text-n-ruby-11">
        {{ t(key(error)) }}
      </p>
      <template v-if="review">
        <p
          v-if="review.company || review.establishment"
          class="break-words text-xs text-n-slate-11"
        >
          {{
            [review.company, review.establishment].filter(Boolean).join(' · ')
          }}
        </p>
        <p
          v-if="review.shared"
          class="rounded-lg bg-n-amber-2 p-2 text-n-amber-11"
        >
          {{ t(key('shared')) }}
        </p>
        <p
          v-if="review.identity"
          role="status"
          class="rounded-lg bg-n-solid-2 p-2 font-medium"
        >
          {{
            t(key(review.identity.status), { id: review.identity.recipient_id })
          }}
        </p>
        <ul v-else-if="review.candidates.length" class="grid gap-2">
          <li
            v-for="entry in review.candidates"
            :key="entry.id"
            class="grid min-w-0 gap-1 rounded-lg border border-n-weak p-3"
          >
            <p class="break-words font-medium">{{ entry.name }}</p>
            <p class="text-xs text-n-slate-11">
              {{ t(key(entry.kind)) }} ·
              {{ entry.company || t(key('no_company')) }}
            </p>
            <label
              v-for="route in entry.conversations"
              :key="route.id"
              class="flex items-center gap-2"
            >
              <input
                v-model="choice"
                type="radio"
                :value="`${entry.id}:${route.id}`"
                :disabled="saving"
              />
              {{ t(key('conversation'), { number: route.number }) }}
            </label>
            <label
              v-if="entry.can_create && !entry.conversations.length"
              class="flex items-center gap-2"
            >
              <input
                v-model="choice"
                type="radio"
                :value="`${entry.id}:`"
                :disabled="saving"
              />
              {{ t(key('new_email')) }}
            </label>
            <p
              v-if="!entry.can_create && !entry.conversations.length"
              class="text-xs text-n-slate-11"
            >
              {{ t(key('route_missing')) }}
            </p>
          </li>
        </ul>
        <p v-else>{{ t(key('no_candidates')) }}</p>
        <label v-if="review.identity || choice" class="grid gap-1">
          {{ t(key('reason')) }}
          <textarea
            v-model="reason"
            rows="2"
            maxlength="500"
            :disabled="saving"
            class="rounded-lg border border-n-weak bg-n-solid-1 p-2"
          />
        </label>
        <Button
          v-if="review.identity || choice"
          type="button"
          size="sm"
          class="justify-self-start"
          :disabled="saving || reason.trim().length < 3"
          :label="t(key(review.identity ? 'revoke' : 'confirm'))"
          @click="submit(!!review.identity)"
        />
      </template>
    </div>
  </details>
</template>
