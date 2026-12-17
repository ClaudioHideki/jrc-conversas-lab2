<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import ServiceDeskState from '../components/ServiceDeskState.vue';
import { provideServiceDesk } from '../composables/useServiceDesk';
import TicketFormView from './TicketFormView.vue';
import '../serviceDesk.css';

defineProps({ companyId: { type: [String, Number], required: true } });
const emit = defineEmits(['close', 'created']);
const { t } = useI18n();
const session = provideServiceDesk();
const dialog = ref(null);
const form = ref(null);
const mayCreate = computed(
  () =>
    session.state.context?.effective_permissions?.includes(
      'jrc_service_desk_customers_view'
    ) &&
    session.state.context.units.some(unit => unit.permissions.create_ticket)
);
const close = () => {
  if (!form.value?.busy) emit('close');
};
onMounted(() => dialog.value?.showModal());
onBeforeUnmount(() => dialog.value?.close());
</script>

<template>
  <dialog
    ref="dialog"
    :aria-label="t('JRC_SERVICE_DESK.SCREENS.new')"
    class="fixed inset-0 m-auto max-h-[90dvh] w-[calc(100%-2rem)] overflow-y-auto rounded-2xl border border-n-weak bg-n-background p-0 text-n-slate-12 shadow-xl backdrop:bg-black/50 backdrop:backdrop-blur-sm"
    :class="form?.advanced ? 'max-w-6xl' : 'max-w-3xl'"
    @cancel.prevent="close"
  >
    <div class="jrc-service-desk-root block p-4 sm:p-6">
      <div class="mb-2 flex justify-end">
        <Button
          :aria-label="t('JRC_SERVICE_DESK.COMMON.close')"
          icon="i-lucide-x"
          variant="ghost"
          color="slate"
          size="sm"
          :disabled="form?.busy"
          @click="close"
        />
      </div>
      <TicketFormView
        v-if="session.state.status === 'ready' && mayCreate"
        ref="form"
        :master-company-id="companyId"
        @close="emit('close')"
        @created="emit('created')"
      />
      <ServiceDeskState
        v-else
        :status="
          session.state.status === 'ready' ? 'denied' : session.state.status
        "
        :retry="session.state.status !== 'ready'"
        @retry="session.retry()"
      />
    </div>
  </dialog>
</template>
