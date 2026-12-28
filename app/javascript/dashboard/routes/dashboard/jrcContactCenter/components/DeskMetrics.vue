<script setup>
defineProps({ items: { type: Array, required: true } });
</script>

<template>
  <div class="grid grid-cols-2 gap-2 lg:grid-cols-4">
    <div
      v-for="[label, value, icon, color] in items"
      :key="label"
      class="flex min-w-0 items-center gap-3 rounded-xl border border-blue-100 bg-gradient-to-b from-white to-blue-50/80 px-3 py-3 shadow-sm dark:border-slate-700 dark:from-slate-800 dark:to-slate-900"
    >
      <span
        class="inline-flex size-10 shrink-0 items-center justify-center rounded-full"
        :class="color"
      >
        <span class="size-6" :class="icon" />
      </span>
      <div>
        <strong class="block text-xl leading-6 tabular-nums">{{
          value ?? '—'
        }}</strong
        ><span class="text-xs font-semibold">{{ label }}</span>
      </div>
    </div>
  </div>
</template>
