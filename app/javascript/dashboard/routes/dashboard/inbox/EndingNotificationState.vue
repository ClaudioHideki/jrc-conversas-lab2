<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import { validEndingNotification } from './endingNotificationContract';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  qualificationId: { type: [String, Number], required: true },
  executionId: { type: String, required: true },
  authorityKey: { type: String, required: true },
  notification: { type: Object, required: true },
  readOnly: { type: Boolean, default: false },
  disabled: { type: Boolean, default: false },
});
const emit = defineEmits(['refresh', 'busy']);
const { t } = useI18n();
const labels = computed(() => ({
  TITLE: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.TITLE'),
  PENDING: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.PENDING'),
  DELIVERED: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.DELIVERED'),
  FAILED: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.FAILED'),
  BLOCKED: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.BLOCKED'),
  RETRY: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.RETRY'),
  CONFIRM: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.CONFIRM'),
  REVIEW: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.REVIEW'),
  CANCEL: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.CANCEL'),
  HINT: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.HINT'),
  RECORDED: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.RECORDED'),
  UNKNOWN: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.UNKNOWN'),
  DENIED: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.DENIED'),
  CONFLICT: t('JRC_CONTACT_CENTER.ENDING_NOTIFICATIONS.CONFLICT'),
}));
const text = key => labels.value[key];
const busy = ref(false);
const opened = ref(false);
const confirmed = ref(false);
const message = ref('');
const identity = computed(() =>
  JSON.stringify([
    props.accountId,
    props.qualificationId,
    props.executionId,
    props.authorityKey,
    props.readOnly,
    props.notification,
  ])
);
const valid = computed(() =>
  validEndingNotification(props.notification, props.executionId)
);
const canRetry = computed(
  () => valid.value && !props.readOnly && Boolean(props.notification.review)
);
let generation = 0;
let controller;
const reset = () => {
  generation += 1;
  controller?.abort();
  busy.value = false;
  opened.value = false;
  confirmed.value = false;
  message.value = '';
  emit('busy', false);
};
const review = () => {
  if (props.disabled || busy.value || !canRetry.value) return;
  opened.value = true;
  confirmed.value = false;
  message.value = '';
};
const submit = async () => {
  if (
    !canRetry.value ||
    !opened.value ||
    !confirmed.value ||
    busy.value ||
    props.disabled
  )
    return;
  const source = identity.value;
  generation += 1;
  const request = generation;
  const id = props.notification.id;
  const input = JSON.parse(JSON.stringify(props.notification.review));
  controller = new AbortController();
  busy.value = true;
  message.value = '';
  emit('busy', true);
  try {
    const response = await API.retryEndingNotification(
      props.accountId,
      props.qualificationId,
      id,
      input,
      { signal: controller.signal }
    );
    if (request !== generation || source !== identity.value) return;
    const data = response.data;
    if (
      data.account_id !== String(props.accountId) ||
      data.recorded !== true ||
      data.notification?.id !== id ||
      !validEndingNotification(data.notification, props.executionId)
    )
      throw new Error('Invalid notification recovery receipt');
    opened.value = false;
    confirmed.value = false;
    message.value = 'RECORDED';
    emit('refresh');
  } catch (error) {
    if (request !== generation || source !== identity.value) return;
    confirmed.value = false;
    const status = error.response?.status;
    if ([401, 403, 404].includes(status)) message.value = 'DENIED';
    else if (status === 409) message.value = 'CONFLICT';
    else message.value = 'UNKNOWN';
    if (message.value === 'DENIED') opened.value = false;
  } finally {
    if (request === generation) {
      busy.value = false;
      emit('busy', false);
    }
  }
};
watch(identity, reset, { flush: 'sync' });
onBeforeUnmount(reset);
</script>

<template>
  <div class="contents">
    <section
      v-if="valid"
      class="min-w-0 space-y-2 rounded-lg border border-n-weak p-3 text-sm"
      data-ending-notification-state
    >
      <p class="break-words font-semibold">{{ text('TITLE') }}</p>
      <p class="text-n-slate-12" data-ending-notification-status>
        {{ text(notification.state.toUpperCase()) }}
      </p>
      <p
        v-if="message"
        :role="message === 'RECORDED' ? 'status' : 'alert'"
        class="break-words text-n-slate-11"
      >
        {{ text(message) }}
      </p>
      <button
        v-if="canRetry && !opened"
        type="button"
        :disabled="busy || disabled"
        class="max-w-full whitespace-normal rounded-lg border border-n-blue-6 bg-n-blue-2 px-3 py-2 text-n-blue-11 disabled:opacity-40"
        data-review-ending-notification
        @click="review"
      >
        {{ text('RETRY') }}
      </button>
      <div
        v-if="opened && canRetry"
        class="space-y-3"
        data-ending-notification-review
      >
        <p class="break-words text-n-slate-11">{{ text('HINT') }}</p>
        <label class="flex items-start gap-2">
          <input
            v-model="confirmed"
            type="checkbox"
            :disabled="busy || disabled"
            data-confirm-ending-notification
          />
          <span>{{ text('REVIEW') }}</span>
        </label>
        <div class="flex flex-wrap gap-2">
          <button
            type="button"
            :disabled="!confirmed || busy || disabled"
            class="max-w-full whitespace-normal rounded-lg bg-n-blue-9 px-3 py-2 text-white disabled:opacity-40"
            data-submit-ending-notification
            @click="submit"
          >
            {{ text('CONFIRM') }}
          </button>
          <button
            type="button"
            :disabled="busy || disabled"
            class="rounded-lg border border-n-weak px-3 py-2 disabled:opacity-40"
            data-cancel-ending-notification
            @click="reset"
          >
            {{ text('CANCEL') }}
          </button>
        </div>
      </div>
    </section>
  </div>
</template>
