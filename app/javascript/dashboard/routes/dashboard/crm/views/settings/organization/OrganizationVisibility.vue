<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { ui } from './organizationUi';

const props = defineProps({
  group: { type: Object, required: true },
  saving: Boolean,
  actions: { type: Object, required: true },
});
const { t } = useI18n();
const editing = ref(false);
const enabled = ref(false);
watch(
  () => props.group.scope_enforcement_enabled,
  value => {
    if (!editing.value) enabled.value = value === true;
  },
  { immediate: true }
);
const cancel = () => {
  enabled.value = props.group.scope_enforcement_enabled === true;
  editing.value = false;
};
const save = async () => {
  if (
    await props.actions.saveSettings({
      group_name: props.group.name,
      scope_enforcement_enabled: enabled.value,
      approval_authorities: props.group.approval_authorities || {},
    })
  ) {
    editing.value = false;
  }
};
</script>

<template>
  <section :class="ui.panel">
    <div class="flex flex-wrap items-center gap-4 px-4 py-3">
      <div class="flex items-center gap-2 text-sm font-semibold">
        <i aria-hidden="true" class="i-lucide-eye size-5 text-n-blue-11" />
        {{ t('CRM.ORGANIZATION_LAYOUT.VISIBILITY.TITLE') }}
      </div>
      <label class="flex min-w-0 flex-1 cursor-pointer items-center gap-3">
        <input
          v-model="enabled"
          type="checkbox"
          role="switch"
          :aria-label="t('CRM.ORGANIZATION_LAYOUT.VISIBILITY.LIMIT')"
          :aria-checked="enabled"
          :disabled="saving"
          class="peer sr-only"
          @change="editing = true"
        />
        <span
          aria-hidden="true"
          class="relative h-6 w-10 shrink-0 rounded-full bg-n-slate-6 transition-colors after:absolute after:left-0.5 after:top-0.5 after:size-5 after:rounded-full after:bg-white after:shadow-sm after:transition-transform peer-checked:bg-n-brand peer-checked:after:translate-x-4 peer-focus-visible:outline peer-focus-visible:outline-2 peer-focus-visible:outline-offset-2 peer-focus-visible:outline-n-brand"
        />
        <span class="text-xs leading-relaxed">
          <strong class="block">
            {{ t('CRM.ORGANIZATION_LAYOUT.VISIBILITY.LIMIT') }}
          </strong>
          <span class="text-n-slate-11">
            {{ t('CRM.ORGANIZATION_LAYOUT.VISIBILITY.HELP') }}
          </span>
        </span>
      </label>
      <button
        type="button"
        :class="ui.secondary"
        :disabled="saving"
        :aria-expanded="editing"
        @click="editing ? cancel() : (editing = true)"
      >
        <i aria-hidden="true" class="i-lucide-settings size-4" />
        {{ t('CRM.ORGANIZATION_LAYOUT.VISIBILITY.CONFIGURE') }}
      </button>
    </div>
    <form
      v-if="editing"
      class="space-y-3 border-t border-n-weak p-4"
      @submit.prevent="save"
    >
      <p class="text-xs leading-relaxed text-n-slate-11">
        {{ t('CRM.ORGANIZATION.ENFORCE_SCOPE_HELP') }}
      </p>
      <div class="flex flex-wrap justify-end gap-2">
        <button
          type="button"
          :disabled="saving"
          :class="ui.secondary"
          @click="cancel"
        >
          {{ t('CRM.CANCEL') }}
        </button>
        <button type="submit" :disabled="saving" :class="ui.primary">
          {{ t('CRM.ORGANIZATION_LAYOUT.SAVE_CHANGES') }}
        </button>
      </div>
    </form>
  </section>
</template>
