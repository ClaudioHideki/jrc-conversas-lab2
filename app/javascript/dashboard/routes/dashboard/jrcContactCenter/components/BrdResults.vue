<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({ result: { type: Object, required: true } });
const { t, tm, rt } = useI18n();
const labels = computed(() => tm('JRC_CONTACT_CENTER.BRD_SUITE.FIELDS'));
function columnLabel(key) {
  const translation = labels.value[key];
  return Object.hasOwn(labels.value, key)
    ? rt(translation)
    : key.charAt(0).toUpperCase() + key.slice(1).replaceAll('_', ' ');
}
const query = ref('');
const page = ref(1);
const limit = 20;
const keysOf = rows => [...new Set(rows.flatMap(row => Object.keys(row)))];
const rows = computed(() => {
  const term = query.value.trim().toLocaleLowerCase();
  return (props.result.rows || []).filter(row =>
    Object.values(row).some(value =>
      String(value).toLocaleLowerCase().includes(term)
    )
  );
});
const visible = computed(() =>
  rows.value.slice((page.value - 1) * limit, page.value * limit)
);
const columns = computed(() => keysOf(visible.value));
const audio = computed(() => {
  const media = props.result.media;
  return ['audio/wav', 'audio/mpeg'].includes(media?.mime) &&
    /^[a-zA-Z0-9+/]+=*$/.test(media.data)
    ? 'data:' + media.mime + ';base64,' + media.data
    : '';
});
watch(query, () => {
  page.value = 1;
});
function csvCell(value) {
  const text = String(value ?? '').replace(/"/g, '""');
  return '"' + (/^\s*[=+\-@]/.test(text) ? "'" : '') + text + '"';
}
function download() {
  const keys = keysOf(rows.value);
  const lines = [keys, ...rows.value.map(row => keys.map(key => row[key]))];
  const content = lines.map(line => line.map(csvCell).join(';')).join('\r\n');
  const link = document.createElement('a');
  link.href = URL.createObjectURL(
    new Blob(['\uFEFF', content], { type: 'text/csv;charset=utf-8' })
  );
  link.download = 'pabx.csv';
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 5000);
}
</script>

<template>
  <div class="mt-3 min-w-0">
    <audio v-if="audio" controls preload="none" :src="audio" class="w-full" />
    <template v-else-if="result.rows?.length">
      <div class="mb-2 flex flex-wrap items-center gap-2">
        <input
          v-model="query"
          class="!mb-0 flex-1"
          type="search"
          :placeholder="t('JRC_CONTACT_CENTER.BRD_SUITE.SEARCH')"
          :aria-label="t('JRC_CONTACT_CENTER.BRD_SUITE.SEARCH')"
        />
        <span>{{
          t('JRC_CONTACT_CENTER.BRD_SUITE.COUNT', { count: rows.length })
        }}</span>
        <button
          class="text-n-blue-11"
          type="button"
          :disabled="!rows.length"
          @click="download"
        >
          {{ t('JRC_CONTACT_CENTER.BRD_SUITE.CSV') }}
        </button>
      </div>
      <div class="overflow-auto rounded-lg border border-n-weak">
        <table class="w-full text-start text-xs">
          <thead class="bg-n-alpha-2">
            <tr>
              <th
                v-for="key in columns"
                :key="key"
                class="px-3 py-2 text-start"
              >
                {{ columnLabel(key) }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="(row, index) in visible"
              :key="index"
              class="border-t border-n-weak"
            >
              <td
                v-for="key in columns"
                :key="key"
                class="max-w-xs break-words px-3 py-2"
              >
                {{ row[key] }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <div
        v-if="rows.length > limit"
        class="mt-2 flex items-center justify-end gap-3"
      >
        <button type="button" :disabled="page === 1" @click="page--">
          {{ t('JRC_CONTACT_CENTER.BRD_SUITE.PREVIOUS') }}
        </button>
        <span>{{ page }}</span>
        <button
          type="button"
          :disabled="page * limit >= rows.length"
          @click="page++"
        >
          {{ t('JRC_CONTACT_CENTER.BRD_SUITE.NEXT') }}
        </button>
      </div>
    </template>
    <p v-else>{{ t('JRC_CONTACT_CENTER.BRD_SUITE.EMPTY') }}</p>
  </div>
</template>
