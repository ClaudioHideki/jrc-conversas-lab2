<script setup>
import { useI18n } from 'vue-i18n';

defineProps({
  section: { type: String, required: true },
  label: { type: String, required: true },
});
const emit = defineEmits(['select']);
const { t } = useI18n();
const sections = [
  ['client', 'CLIENT', 'i-lucide-user-round'],
  ['items', 'ITEMS', 'i-lucide-layers-3'],
  ['terms', 'TERMS', 'i-lucide-file-text'],
  ['delivery', 'DELIVERY', 'i-lucide-send'],
];
</script>

<template>
  <nav
    class="flex shrink-0 gap-2 overflow-x-auto border-b border-n-weak px-3 pt-2 sm:px-5"
    :aria-label="label"
  >
    <button
      v-for="[key, name, icon] in sections"
      :key="key"
      type="button"
      :aria-current="section === key ? 'location' : undefined"
      class="inline-flex shrink-0 items-center gap-2 rounded-t-lg border-b-2 px-3 py-2 text-sm font-semibold"
      :class="
        section === key
          ? 'border-n-brand bg-n-blue-3 text-n-blue-11'
          : 'border-transparent text-n-slate-11'
      "
      @click="emit('select', key)"
    >
      <i :class="icon" class="size-4" aria-hidden="true" />
      {{ t('CRM.PROPOSAL_LAYOUT.' + name) }}
    </button>
  </nav>
</template>
