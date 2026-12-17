<script setup>
import { useI18n } from 'vue-i18n';

defineProps({ summary: { type: Object, default: null }, loading: Boolean });
const { t } = useI18n();
const metrics = ['pending', 'approved', 'rejected', 'due_today'];
</script>

<template>
  <section
    :aria-label="t('JRC_APPROVALS.workspace.indicators')"
    :aria-busy="loading"
    class="min-w-0"
  >
    <dl
      class="grid grid-cols-2 gap-x-4 gap-y-3 border-y border-n-weak py-3 lg:grid-cols-4"
    >
      <div
        v-for="key in metrics"
        :key="key"
        class="flex min-w-0 flex-wrap items-baseline justify-between gap-x-2 border-n-weak px-2 lg:border-r lg:last:border-0"
      >
        <dt class="text-sm text-n-slate-11">
          {{ t(`JRC_APPROVALS.workspace.metrics.${key}`) }}
        </dt>
        <dd
          class="text-lg font-semibold tabular-nums text-n-slate-12"
          :data-metric="key"
        >
          {{ typeof summary?.[key] === 'number' ? summary[key] : '—' }}
        </dd>
      </div>
    </dl>
    <p class="mt-2 text-xs text-n-slate-11">
      {{ t('JRC_APPROVALS.workspace.indicatorScope') }}
      <span v-if="summary?.time_zone"> · {{ summary.time_zone }}</span>
    </p>
  </section>
</template>
