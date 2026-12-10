<script setup>
import { useI18n } from 'vue-i18n';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import { tones } from '../helpers/visualTheme';
defineProps({
  displayValue: { type: String, default: '' },
  hint: { type: String, default: '' },
  compact: { type: Boolean, default: false },
  interactive: { type: Boolean, default: false },
  label: { type: String, required: true },
  tone: {
    type: String,
    default: 'blue',
    validator: value => Object.hasOwn(tones, value),
  },
  icon: { type: String, default: 'i-lucide-chart-no-axes-combined' },
  value: {
    type: Number,
    default: null,
    validator: value =>
      value === null || (Number.isSafeInteger(value) && value >= 0),
  },
});
defineEmits(['activate']);
const { t } = useI18n();
</script>

<template>
  <component
    :is="interactive ? 'button' : 'section'"
    :type="interactive ? 'button' : undefined"
    class="relative isolate flex flex-col gap-3 overflow-hidden border border-white/70 bg-gradient-to-br text-start shadow-md shadow-blue-900/10 transition hover:shadow-lg focus-visible:ring-2 focus-visible:ring-n-blue-9 dark:border-n-weak"
    :class="[
      tones[tone].gradient,
      compact ? 'rounded-xl p-3 !gap-2' : 'rounded-2xl p-4',
      interactive ? 'cursor-pointer hover:border-n-blue-8' : '',
    ]"
    :title="
      hint ||
      (value === null
        ? t('JRC_SERVICE_DESK.OVERVIEW.kpi_help')
        : t('JRC_SERVICE_DESK.OPS.kpi_rule'))
    "
    :aria-label="`${label}: ${value === null ? t('JRC_SERVICE_DESK.OVERVIEW.kpi_label') : displayValue || value}`"
    @click="interactive && $emit('activate')"
  >
    <span
      aria-hidden="true"
      class="pointer-events-none absolute -bottom-12 -right-6 -z-10 h-32 w-48 -rotate-12 rounded-full bg-white/25"
    />
    <div class="flex items-center justify-between gap-2">
      <span class="text-xs font-medium text-n-slate-11">
        {{ label }}
      </span>
      <span
        class="grid size-8 shrink-0 place-content-center rounded-lg"
        :class="tones[tone].soft"
      >
        <Icon :icon="icon" class="size-5" />
      </span>
    </div>
    <strong
      class="leading-none font-bold tabular-nums"
      :class="[
        compact ? 'text-2xl' : 'text-3xl',
        value === null ? 'text-n-slate-11' : tones[tone].text,
      ]"
    >
      {{
        value === null
          ? t('JRC_SERVICE_DESK.COMMON.no_value')
          : displayValue || value
      }}
    </strong>
    <span v-if="!compact" class="text-xs text-n-slate-11">
      {{
        hint ||
        t(
          value === null
            ? 'JRC_SERVICE_DESK.COMMON.not_available'
            : 'JRC_SERVICE_DESK.OPS.real_count'
        )
      }}
    </span>
  </component>
</template>
