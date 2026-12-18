<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import TeamQueueLinksPanel from './TeamQueueLinksPanel.vue';

defineProps({
  accountId: { type: [String, Number], required: true },
  teamId: { type: String, required: true },
  teamName: { type: String, required: true },
});
const emit = defineEmits(['changed', 'denied']);
const { t } = useI18n();
const dialog = ref(null);
const opened = ref(false);
const busy = ref(false);
const open = () => {
  opened.value = true;
  dialog.value?.open();
};
const deny = () => {
  dialog.value?.close();
  emit('denied');
};
</script>

<template>
  <button
    type="button"
    class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
    :data-team-queues-open="teamId"
    @click="open"
  >
    {{ t('JRC_CONTACT_CENTER_TEAMS.OPEN') }}
  </button>
  <Dialog
    ref="dialog"
    contained
    :title="t('JRC_CONTACT_CENTER_TEAMS.TITLE')"
    :show-confirm-button="false"
    :dismissible="!busy"
    :show-cancel-button="!busy"
    @close="opened = false"
  >
    <h3 class="mb-4 break-words text-lg font-semibold">{{ teamName }}</h3>
    <TeamQueueLinksPanel
      v-if="opened"
      :account-id="accountId"
      :team-id="teamId"
      @busy="busy = $event"
      @changed="emit('changed')"
      @denied="deny"
    />
  </Dialog>
</template>
