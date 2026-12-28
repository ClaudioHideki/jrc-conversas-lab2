<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  draft: { type: Object, required: true },
  choices: { type: Object, required: true },
});
const emit = defineEmits(['focus']);
const { t } = useI18n();
const entry = (type, id) =>
  props.choices[type]?.find(item => item.id === id && item.external_id);
const sound = computed(() => entry('audio', props.draft.audio));
const icons = {
  ivr: 'i-lucide-workflow',
  queues: 'i-lucide-users',
  extensions: 'i-lucide-phone',
  hangup: 'i-lucide-phone-off',
  hours: 'i-lucide-clock',
};
const exits = computed(() =>
  props.draft.routes.map(route => {
    const number = String(route.key);
    const valid =
      /^(?:[0-9]|99)$/.test(number) &&
      props.draft.routes.filter(row => String(row.key) === number).length === 1;
    const destination =
      route.type === 'hangup'
        ? t('JRC_CONTACT_CENTER.SIMULATION.END')
        : entry(route.type, route.target)?.name;
    return {
      number: number || '—',
      valid: Boolean(valid && destination),
      icon: icons[route.type],
      name: destination || t('JRC_CONTACT_CENTER.SIMULATION.UNKNOWN'),
    };
  })
);
</script>

<template>
  <section
    data-brd-menu-map
    class="rounded-xl border border-blue-200 bg-blue-50/60 p-4 text-blue-950 dark:bg-slate-900 dark:text-white"
  >
    <h3 class="font-bold">{{ t('JRC_CONTACT_CENTER.BRD_TOOLS.FLOW') }}</h3>
    <p class="mb-4 text-sm">{{ t('JRC_CONTACT_CENTER.BRD_TOOLS.REVIEW') }}</p>
    <div
      class="mx-auto max-w-sm rounded-xl bg-blue-700 p-3 text-center text-white shadow-sm"
    >
      <strong>{{
        draft.name || t('JRC_CONTACT_CENTER.BRD_TOOLS.DRAFT')
      }}</strong>
      <div class="flex items-center justify-center gap-2 text-sm">
        <span class="i-lucide-volume-2 size-4" />
        {{ sound?.name || t('JRC_CONTACT_CENTER.BRD_TOOLS.AUDIO') }}
      </div>
      <div class="text-xs">
        {{
          t('JRC_CONTACT_CENTER.BRD_TOOLS.TIMING', {
            timeout: draft.timeout,
            repeat: draft.repeat,
          })
        }}
      </div>
    </div>
    <div class="mx-auto h-4 w-px bg-blue-400" />
    <div
      class="grid gap-x-2 border-t border-blue-400 sm:grid-cols-2 lg:grid-cols-3"
    >
      <div v-for="(exit, index) in exits" :key="index" class="min-w-0">
        <div class="mx-auto h-3 w-px bg-blue-400" />
        <button
          type="button"
          :data-map-focus="index"
          class="flex h-auto w-full flex-col items-start gap-1 rounded-lg border p-3 text-left hover:shadow-md focus:ring-2"
          :class="
            exit.valid
              ? 'border-blue-200 bg-white text-blue-950'
              : 'border-amber-400 bg-amber-50 text-amber-950'
          "
          @click="emit('focus', index)"
        >
          <span class="text-xs font-bold">{{
            t('JRC_CONTACT_CENTER.BRD_TOOLS.KEY', { digit: exit.number })
          }}</span>
          <span class="flex items-center gap-2 break-all text-sm">
            <span class="size-4 shrink-0" :class="exit.icon" />
            {{ exit.name }}
          </span>
          <span v-if="!exit.valid" class="text-xs">{{
            t('JRC_CONTACT_CENTER.BRD_TOOLS.INVALID')
          }}</span>
        </button>
      </div>
    </div>
  </section>
</template>
