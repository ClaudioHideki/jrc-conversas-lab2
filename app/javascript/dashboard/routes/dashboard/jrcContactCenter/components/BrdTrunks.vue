<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  trunks: { type: Array, required: true },
  sources: { type: Array, required: true },
});
const { t } = useI18n();
const query = ref('');
const rows = computed(() => {
  const allowed = new Map();
  props.trunks
    .filter(id => Number.isSafeInteger(id) && id > 0)
    .forEach(id => allowed.set(String(id), []));
  props.sources.forEach(row => {
    if (/^\d{3,4}$/.test(row.name))
      allowed.get(String(row.trunk))?.push(row.name);
  });
  const term = query.value.trim();
  return [...allowed]
    .map(([id, extensions]) => ({
      id,
      extensions: extensions.sort((a, b) => Number(a) - Number(b)),
    }))
    .filter(
      row => row.id.includes(term) || row.extensions.some(n => n.includes(term))
    );
});
</script>

<template>
  <section data-brd-trunks class="space-y-3">
    <p class="rounded-lg bg-blue-50 px-4 py-3 text-blue-900">
      {{ t('JRC_CONTACT_CENTER.BRD_TOOLS.TRUNK_INFO') }}
    </p>
    <label class="block text-sm font-semibold">
      <span>{{ t('JRC_CONTACT_CENTER.BRD_TOOLS.SEARCH') }}</span>
      <input
        v-model.trim="query"
        type="search"
        inputmode="numeric"
        class="m-0 mt-1 w-full rounded-lg"
      />
    </label>
    <div v-if="rows.length" class="grid gap-3 sm:grid-cols-2">
      <article
        v-for="row in rows"
        :key="row.id"
        class="rounded-xl border border-blue-100 p-4"
      >
        <h3 class="flex items-center gap-2 text-base font-bold">
          <span class="i-lucide-network size-5 text-blue-600" />
          {{ t('JRC_CONTACT_CENTER.BRD_TOOLS.TRUNK', { id: row.id }) }}
        </h3>
        <p class="mt-2 text-sm">
          {{
            t('JRC_CONTACT_CENTER.BRD_TOOLS.COUNT', {
              count: row.extensions.length,
            })
          }}
        </p>
        <ul class="mt-2 flex list-none flex-wrap gap-2 p-0">
          <li
            v-for="(number, index) in row.extensions"
            :key="index"
            class="list-none rounded-md bg-blue-50 px-2 py-1 font-mono text-blue-900"
          >
            {{ number }}
          </li>
        </ul>
      </article>
    </div>
    <p v-else role="status">{{ t('JRC_CONTACT_CENTER.BRD_TOOLS.EMPTY') }}</p>
  </section>
</template>
