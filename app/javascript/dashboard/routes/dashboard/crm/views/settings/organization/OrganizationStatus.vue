<script setup>
import { useI18n } from 'vue-i18n';

defineProps({ active: Boolean });
const { t } = useI18n();
</script>

<template>
  <span
    class="inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-2.5 py-1 text-xs font-medium"
    :class="
      active ? 'bg-n-teal-3 text-n-teal-11' : 'bg-n-slate-3 text-n-slate-11'
    "
  >
    <span aria-hidden="true" class="size-1.5 rounded-full bg-current" />
    {{ t(active ? 'CRM.ORGANIZATION.ACTIVE' : 'CRM.ORGANIZATION.INACTIVE') }}
  </span>
</template>
