<script setup>
import { computed, defineAsyncComponent } from 'vue';
import { useI18n } from 'vue-i18n';
import { useCustomerMaster } from '../../jrcCustomers/useCustomerMaster';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  modelValue: { type: [String, Number], default: '' },
  disabled: { type: Boolean, default: false },
  kind: {
    type: String,
    default: 'contact',
    validator: value => ['contact', 'company'].includes(value),
  },
});
const emit = defineEmits(['update:modelValue']);
const ContactPicker = defineAsyncComponent(
  () => import('../../jrcCustomers/components/ContactPicker.vue')
);
const CompanyPicker = defineAsyncComponent(
  () => import('../../jrcCustomers/components/CompanyPicker.vue')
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
      :data-recording-customer-filter="kind === 'contact' ? '' : null"
      :data-recording-company-filter="kind === 'company' ? '' : null"
    >
      <legend class="mb-1">
        {{
          t(
            kind === 'company'
              ? 'JRC_CONTACT_CENTER.RECORDINGS.CUSTOMER_COMPANY'
              : 'JRC_CONTACT_CENTER.VISUAL.CLIENTE'
          )
        }}
      </legend>
      <component
        :is="kind === 'company' ? CompanyPicker : ContactPicker"
        :key="`${master.identity.value}-${kind}`"
        :model-value="modelValue || null"
        :disabled="disabled"
        @update:model-value="update"
      />
    </fieldset>
  </div>
</template>
