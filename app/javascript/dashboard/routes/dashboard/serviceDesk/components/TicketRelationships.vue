<script setup>
import { useI18n } from 'vue-i18n';
import OperationsLinks from '../../jrcOperations/components/OperationsLinks.vue';
import TicketAssetLinks from './TicketAssetLinks.vue';
import CustomerContextPanel from './CustomerContextPanel.vue';
import Panel from './ServiceDeskPanel.vue';

defineProps({ ticket: { type: Object, required: true } });
const { t } = useI18n();
</script>

<template>
  <Panel :title="t('JRC_SERVICE_DESK.TICKET.tabs.related')" flat>
    <div class="grid gap-3">
      <OperationsLinks :ticket-id="ticket.id" :title="ticket.title" />
      <TicketAssetLinks :ticket="ticket" />
      <CustomerContextPanel
        v-if="ticket.permissions.view_customer"
        :ticket="ticket"
      />
    </div>
  </Panel>
</template>
