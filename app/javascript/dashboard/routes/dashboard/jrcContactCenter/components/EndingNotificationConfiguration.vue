<script setup>
import { computed, ref, watch } from 'vue';
import { useEndingAutomationLabels } from '../composables/useEndingAutomationLabels';

const props = defineProps({
  value: { type: Boolean, default: null },
  timing: { type: String, required: true },
  mode: { type: String, required: true },
  destinations: { type: Array, required: true },
  disabled: { type: Boolean, default: false },
});
const emit = defineEmits(['save', 'cancel']);
const text = useEndingAutomationLabels();
const enabled = ref(props.value === true);
const reviewed = ref(false);
const canApply = computed(
  () => !props.disabled && reviewed.value && props.destinations.length > 0
);
watch(enabled, () => {
  reviewed.value = false;
});
const apply = () => {
  if (canApply.value) emit('save', enabled.value);
};
</script>

<template>
  <section
    class="min-w-0 space-y-4 text-n-slate-12"
    data-ending-notification-configuration
  >
    <h4 class="text-base font-semibold">
      {{ text('NOTIFY_OWNER_CONFIGURATION') }}
    </h4>
    <p class="break-words text-sm text-n-slate-11">
      {{ text('NOTIFY_OWNER_POLICY') }}
    </p>
    <dl
      class="grid min-w-0 gap-3 rounded-lg border border-n-weak p-3 text-sm sm:grid-cols-2"
    >
      <div class="min-w-0">
        <dt class="text-xs text-n-slate-11">{{ text('LIST_DESTINATIONS') }}</dt>
        <dd class="break-words">{{ destinations.join(', ') }}</dd>
      </div>
      <div class="min-w-0">
        <dt class="text-xs text-n-slate-11">{{ text('TIMING') }}</dt>
        <dd class="break-words">{{ timing }}</dd>
      </div>
      <div class="min-w-0">
        <dt class="text-xs text-n-slate-11">{{ text('EXECUTION_MODE') }}</dt>
        <dd class="break-words">{{ mode }}</dd>
      </div>
    </dl>
    <p class="rounded-lg border border-n-weak p-3 text-sm text-n-slate-11">
      {{ text('NOTIFY_OWNER_INHERITED') }}
    </p>
    <label class="flex items-start gap-2 text-sm">
      <input
        v-model="enabled"
        type="checkbox"
        :disabled="disabled"
        class="mt-1"
        data-ending-notify-owner
      />
      <span>{{ text('NOTIFY_OWNER') }}</span>
    </label>
    <label class="flex items-start gap-2 text-sm">
      <input
        v-model="reviewed"
        type="checkbox"
        :disabled="disabled"
        class="mt-1"
        data-ending-notification-reviewed
      />
      <span>{{ text('NOTIFY_OWNER_REVIEW') }}</span>
    </label>
    <div class="flex flex-wrap gap-3">
      <button
        type="button"
        :disabled="!canApply"
        class="max-w-full whitespace-normal rounded-lg bg-n-brand px-3 py-2 text-sm font-semibold text-white disabled:opacity-40"
        data-ending-notification-apply
        @click="apply"
      >
        {{ text('NOTIFY_OWNER_APPLY') }}
      </button>
      <button
        type="button"
        :disabled="disabled"
        class="max-w-full whitespace-normal rounded-lg border border-n-weak px-3 py-2 text-sm disabled:opacity-40"
        data-ending-notification-cancel
        @click="emit('cancel')"
      >
        {{ text('NOTIFY_OWNER_CANCEL') }}
      </button>
    </div>
  </section>
</template>
