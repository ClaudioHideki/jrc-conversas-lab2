<script setup>
import { computed, defineAsyncComponent } from 'vue';
import { useI18n } from 'vue-i18n';
import { useCustomerMaster } from '../../jrcCustomers/useCustomerMaster';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  modelValue: { type: [String, Number], default: '' },
  disabled: { type: Boolean, default: false },
});
const emit = defineEmits(['update:modelValue']);
const ContactPicker = defineAsyncComponent(
  () => import('../../jrcCustomers/components/ContactPicker.vue')
);
const { t } = useI18n();
const master = useCustomerMaster();
const allowed = computed(
  () =>
    master.canAccess.value &&
    String(master.accountId.value) === String(props.accountId)
);
const update = value => {
  if (allowed.value && !props.disabled)
    emit('update:modelValue', value ? String(value) : '');
};
</script>

<template>
  <div class="contents">
    <fieldset
      v-if="allowed"
      class="min-w-0 text-sm"
      :disabled="disabled"
      data-recording-customer-filter
    >
      <legend class="mb-1">{{ t('JRC_CONTACT_CENTER.VISUAL.CLIENTE') }}</legend>
      <ContactPicker
        :key="master.identity.value"
        :model-value="modelValue || null"
        :disabled="disabled"
        @update:model-value="update"
      />
    </fieldset>
  </div>
</template>
