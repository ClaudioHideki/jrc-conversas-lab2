<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  configured: { type: Boolean, required: true },
  available: { type: Boolean, required: true },
  active: { type: Boolean, required: true },
  disabled: { type: Boolean, default: false },
});
const emit = defineEmits(['save', 'remove', 'cancel']);
const { t } = useI18n();
const dialog = ref(null);
const reviewed = ref(false);
const allowed = computed(() => !props.disabled && (!props.active || props.available));
const apply = () => {
  if (allowed.value && reviewed.value) emit('save');
};
watch(() => [props.available, props.active, props.configured, props.disabled], () => {
  reviewed.value = false;
});
onMounted(() => dialog.value.open());
</script>

<template>
  <Dialog
    ref="dialog"
    contained
    :title="t('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.DESTINATIONS.nico')"
    :show-confirm-button="false"
    :show-cancel-button="false"
    :use-form="false"
    :dismissible="!disabled"
    @close="emit('cancel')"
  >
    <section class="min-w-0 space-y-4 text-sm text-n-slate-12" data-ending-nico-configuration>
      <p class="break-words">{{ t('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.NICO_SOURCE') }}</p>
      <p class="break-words text-n-slate-11">{{ t('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.NICO_INDEPENDENT') }}</p>
      <p v-if="!available" role="alert" class="break-words text-n-amber-11">
        {{ t('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.NICO_UNAVAILABLE') }}
      </p>
      <label class="flex items-start gap-2">
        <input v-model="reviewed" type="checkbox" :disabled="!allowed" data-ending-nico-reviewed />
        <span>{{ t('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.NICO_REVIEW') }}</span>
      </label>
    </section>
    <template #footer>
      <div class="flex w-full flex-wrap gap-3">
        <Button type="button" color="slate" variant="faded"
          :label="t('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.BACK')" :disabled="disabled" data-ending-nico-cancel @click="emit('cancel')" />
        <Button v-if="configured" type="button" color="ruby" variant="faded"
          :label="t('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.NICO_REMOVE')" :disabled="disabled" data-ending-nico-remove @click="emit('remove')" />
        <Button type="button" :label="t('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.APPLY')"
          :disabled="!allowed || !reviewed" data-ending-nico-apply @click="apply" />
      </div>
    </template>
  </Dialog>
</template>
