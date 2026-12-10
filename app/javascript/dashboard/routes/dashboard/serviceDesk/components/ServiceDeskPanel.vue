<script setup>
import Icon from 'dashboard/components-next/icon/Icon.vue';
defineProps({
  title: { type: String, default: '' },
  icon: { type: String, default: '' },
  flat: Boolean,
  compact: Boolean,
});
</script>

<template>
  <section
    :class="
      flat
        ? 'min-w-0 border-b border-n-weak pb-4'
        : 'sd-panel !rounded-2xl !border-blue-200/70 shadow-md shadow-blue-900/5 dark:!border-n-weak'
    "
  >
    <header
      v-if="title"
      :class="
        flat
          ? 'mb-3 flex min-h-7 items-center justify-between gap-2'
          : 'sd-panel-heading !bg-gradient-to-r !from-blue-100/80 !via-sky-50 !to-blue-50 dark:!from-n-solid-2 dark:!via-n-solid-2 dark:!to-n-solid-2 ' +
            (compact ? '!px-3 !py-1.5' : '!px-4 !py-3')
      "
    >
      <div class="flex items-center gap-2 min-w-0">
        <Icon
          v-if="icon"
          :icon="icon"
          class="size-4 text-n-blue-11 flex-shrink-0"
        />
        <h2
          class="m-0 font-semibold text-n-slate-12"
          :class="flat ? 'text-base' : 'text-sm'"
        >
          {{ title }}
        </h2>
      </div>
      <slot name="actions"><slot name="action" /></slot>
    </header>
    <div
      :class="flat ? 'min-w-0' : ['sd-panel-body', compact ? '!p-2.5' : '!p-4']"
    >
      <slot />
    </div>
  </section>
</template>
