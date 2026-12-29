<script setup>
import { computed, ref } from 'vue';
import { usePabxCatalogLabel } from './usePabxCatalogLabel';
import { numberRoute, routeIcons } from './pabxNumberRoute';

const props = defineProps({
  resource: { type: String, required: true },
  items: { type: Array, required: true },
  details: { type: Function, required: true },
  choices: { type: Object, default: () => ({}) },
  editable: Boolean,
  disabled: Boolean,
});
const emit = defineEmits(['edit']);
const selected = defineModel({ type: Array, required: true });
const label = usePabxCatalogLabel();
const query = ref('');
const numbers = computed(() => props.resource === 'numbers');
const ivr = computed(() => props.resource === 'ivr');
const headings = computed(() => {
  if (numbers.value) return ['NUMBER', 'NOTE', 'ROUTE'];
  if (ivr.value) return ['MENU', 'AUDIO', 'REPEAT', 'DDR', 'MENU_KEYS'];
  return ['EXTENSION', 'IDENTITY', 'TRUNK', 'RECORDING'];
});
const normalize = text =>
  text.normalize('NFD').replace(/\p{M}/gu, '').toLocaleLowerCase('pt-BR');
function lookup(type, id) {
  if (!id) return null;
  const matches = (props.choices[type] || []).filter(
    item => String(item.external_id) === String(id)
  );
  return matches.length === 1 ? matches[0] : null;
}
function columns(row) {
  if (numbers.value) {
    const saved = row.status === 'same' && lookup('numbers', row.id);
    const local = saved && saved.name === row.name ? saved : null;
    const route = numberRoute(row);
    const linked =
      local &&
      route &&
      local.destination === route &&
      props.choices[route]?.find(item => item.id === local.target);
    return [
      local?.description || '—',
      props.details({
        ...row,
        route_name: row.route_name || linked?.name,
      }),
    ];
  }
  if (ivr.value) {
    const audio = lookup('audio', row.audio_id);
    return [
      audio?.name || (row.audio_id ? '#' + row.audio_id : '—'),
      row.repeat ?? '—',
      { 0: label('NO'), 1: label('YES') }[row.ddr] || '—',
      row.options?.map(item => item.key).join(', ') || '—',
    ];
  }
  const saved = row.status === 'same' && lookup('extensions', row.id);
  const settings = saved && saved.name === row.name ? saved : null;
  const prefix = row.name + ' - ';
  return [
    row.label?.startsWith(prefix)
      ? row.label.slice(prefix.length)
      : row.label || '—',
    settings?.trunk ? '#' + settings.trunk : '—',
    { Y: label('YES'), N: label('NO') }[settings?.recording] || '—',
  ];
}
const rows = computed(() =>
  props.items.map(row => ({ row, cells: columns(row) }))
);
const visible = computed(() => {
  const search = normalize(query.value.trim());
  return rows.value.filter(({ row, cells }) =>
    normalize([row.id, row.name, ...cells].join(' ')).includes(search)
  );
});
const selectable = computed(() =>
  visible.value.filter(item => item.row.revision).map(item => item.row.id)
);
const allSelected = computed(() =>
  selectable.value.every(id => selected.value.includes(id))
);
function selectVisible(checked) {
  const ids = new Set(selectable.value);
  selected.value = checked
    ? [...new Set([...selected.value, ...ids])]
    : selected.value.filter(id => !ids.has(id));
}
</script>

<template>
  <div class="w-full min-w-0 space-y-3">
    <div class="flex flex-wrap items-center gap-3 text-xs">
      <label class="relative w-full sm:max-w-xs">
        <span
          class="i-lucide-search absolute left-3 top-3 size-4 text-blue-600"
        />
        <input
          v-model="query"
          data-search-page
          type="search"
          :placeholder="label('FILTER_PAGE')"
          :aria-label="label('FILTER_PAGE')"
          :disabled="disabled"
          class="!m-0 !h-10 !w-full !rounded-lg !border !border-blue-200 !bg-transparent !pl-9 !text-sm"
        />
      </label>
      <span class="font-semibold text-slate-600 dark:text-slate-200">
        {{ label('RESULTS', { count: visible.length, total: items.length }) }}
      </span>
      <label v-if="selectable.length" class="ml-auto flex items-center gap-2">
        <input
          type="checkbox"
          data-select-page
          :checked="allSelected"
          :disabled="disabled"
          @change="selectVisible($event.target.checked)"
        />
        {{ label('SELECT_SHOWN') }}
      </label>
    </div>
    <div
      class="overflow-x-auto rounded-xl border border-blue-100 dark:border-blue-900"
    >
      <table class="block w-full text-left text-sm md:table" data-remote-table>
        <thead
          class="hidden bg-blue-50 text-xs text-blue-950 md:table-header-group dark:bg-blue-950 dark:text-blue-100"
        >
          <tr>
            <th
              v-for="key in headings"
              :key="key"
              scope="col"
              class="px-3 py-3"
            >
              {{ label(key) }}
            </th>
            <th scope="col" class="px-3 py-3">{{ label('STATE') }}</th>
            <th v-if="editable" scope="col" class="px-3 py-3 text-right">
              {{ label('ACTIONS') }}
            </th>
          </tr>
        </thead>
        <tbody
          class="block divide-y divide-blue-100 md:table-row-group dark:divide-blue-900"
        >
          <tr
            v-for="{ row, cells } in visible"
            :key="row.id"
            :data-remote-id="row.id"
            :data-did="numbers || undefined"
            class="grid grid-cols-2 items-center gap-2 break-words p-3 hover:bg-blue-50/60 md:table-row md:p-0 dark:hover:bg-slate-800"
          >
            <td class="col-span-2 md:p-3">
              <div class="flex items-center gap-2">
                <input
                  v-if="row.revision"
                  v-model="selected"
                  :value="row.id"
                  :aria-label="row.name"
                  :disabled="disabled"
                  type="checkbox"
                />
                <span
                  v-else
                  class="i-lucide-circle-check size-4 shrink-0 text-blue-600"
                />
                <div>
                  <strong class="block tabular-nums">{{ row.name }}</strong>
                  <span class="text-xs text-slate-500 dark:text-slate-300">
                    {{ '#' + row.id }}
                  </span>
                </div>
              </div>
            </td>
            <td
              v-for="(cell, index) in cells"
              :key="index"
              class="min-w-0 md:p-3"
              :class="{ 'col-span-2': !ivr }"
            >
              <span
                class="block text-xs font-semibold text-slate-500 md:hidden dark:text-slate-300"
              >
                {{ label(headings[index + 1]) }}
              </span>
              <span
                v-if="numbers && index === 1"
                data-did-route
                class="flex items-center gap-1.5 text-blue-800 dark:text-blue-200"
              >
                <span
                  class="size-4 shrink-0"
                  :class="
                    routeIcons[numberRoute(row)] || 'i-lucide-circle-help'
                  "
                />
                {{ cell }}
              </span>
              <template v-else>{{ cell }}</template>
            </td>
            <td class="text-xs md:p-3">
              <span
                class="inline-block whitespace-nowrap rounded-full px-2 py-1 font-semibold"
                :class="
                  row.status === 'same'
                    ? 'bg-emerald-50 text-emerald-800'
                    : 'bg-blue-50 text-blue-800'
                "
              >
                {{ label(row.status) }}
              </span>
              <details
                v-if="row.status === 'changed' && row.local"
                class="mt-1"
              >
                <summary class="cursor-pointer">{{ label('CURRENT') }}</summary>
                {{ row.local.name }} {{ details(row.local) }}
              </details>
              <p v-if="row.status !== 'same' && !row.revision">
                {{ label('NO_WRITE') }}
              </p>
            </td>
            <td v-if="editable" class="text-right md:p-3">
              <button
                v-if="row.status === 'same' || row.revision"
                type="button"
                data-remote-edit
                :aria-label="label('EDIT_LABEL', { name: row.name })"
                :disabled="disabled || !!selected.length"
                class="inline-flex items-center gap-1 rounded-lg px-2 py-1.5 font-semibold text-blue-700 hover:bg-blue-100 disabled:opacity-50 dark:text-blue-200 dark:hover:bg-blue-900"
                @click="emit('edit', row)"
              >
                <span class="i-lucide-pencil size-4" />{{ label('EDIT_ROW') }}
              </button>
            </td>
          </tr>
        </tbody>
      </table>
      <p v-if="!visible.length" class="p-5 text-center">
        {{ label(items.length ? 'NO_MATCHES' : 'EMPTY') }}
      </p>
    </div>
  </div>
</template>
