<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import PabxPublication from './PabxPublication.vue';
import ExtensionDialog from './ExtensionDialog.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  rows: { type: Array, required: true },
  loading: Boolean,
  failed: Boolean,
  writable: Boolean,
});
const emit = defineEmits(['retry']);
const pending = ref(false);
const notice = ref('');
const { t } = useI18n();
const text = (key, args = {}) =>
  t('JRC_CONTACT_CENTER.EXTENSION_DESK.' + key, args);
const page = ref(1);
const query = ref('');
const filter = ref('ALL');
const reverse = ref(false);
const publication = ref(null);
const mode = ref('new');
const target = ref(null);
function launch(action, row = null) {
  if (!props.writable) return;
  mode.value = action;
  target.value = row;
  publication.value?.load();
}
async function ask(row, action) {
  if (!props.writable || pending.value || !props.rows.includes(row)) return;
  notice.value = '';
  if (action === 'REMOVE') {
    launch('delete', row);
    return;
  }
  const title = text(action) + ' · ' + row.extension + ' · ' + row.name;
  if (!window.confirm(title + '\n' + text('LOCAL_NOTE'))) return;
  pending.value = true;
  const enabled = action === 'ENABLE';
  try {
    const { data } = await API.extensionAccess(props.accountId, {
      credential_id: row.id,
      revision: row.revision,
      enabled,
      confirm: true,
    });
    if (
      data.state !== 'confirmed' ||
      data.credential_id !== row.id ||
      data.enabled !== enabled
    )
      throw new Error();
    notice.value = enabled ? 'ACCESS_ON' : 'ACCESS_OFF';
  } catch {
    notice.value = 'ACTION_ERROR';
  } finally {
    pending.value = false;
    emit('retry');
  }
}
const size = 10;
const stats = computed(() => {
  const n = props.rows.length;
  const active = props.rows.filter(x => x.enabled).length;
  const ready = props.rows.filter(x => x.configured).length;
  return [
    ['TOTAL', n, 'i-lucide-phone', 'text-blue-600'],
    ['ON', active, 'i-lucide-circle-check', 'text-emerald-600'],
    ['OFF', n - active, 'i-lucide-circle-pause', 'text-amber-600'],
    ['READY', ready, 'i-lucide-shield-check', 'text-violet-600'],
    ['MISSING', n - ready, 'i-lucide-key-round', 'text-slate-500'],
  ];
});
const normalize = value =>
  String(value ?? '')
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase();
const results = computed(() => {
  const q = normalize(query.value.trim());
  const rows = props.rows.filter(
    row =>
      (filter.value === 'ALL' || row.enabled === (filter.value === 'ACTIVE')) &&
      normalize([row.extension, row.name].join(' ')).includes(q)
  );
  return rows.sort(
    (a, b) =>
      String(a.extension).localeCompare(String(b.extension), 'pt-BR', {
        numeric: true,
      }) * (reverse.value ? -1 : 1)
  );
});
watch([query, filter, reverse, () => props.rows], () => {
  page.value = 1;
});
const start = computed(() => (page.value - 1) * size);
const visible = computed(() =>
  results.value.slice(start.value, start.value + size)
);
const secondary =
  'inline-flex min-h-10 items-center justify-center gap-2 rounded-lg border border-indigo-100 bg-white px-3 text-sm font-semibold text-indigo-800 shadow-sm hover:bg-indigo-50 disabled:opacity-40 dark:border-slate-700 dark:bg-slate-900 dark:text-indigo-200';
</script>

<template>
  <section
    data-administration-section
    data-extension-desk
    class="space-y-4 text-sm text-[#122051] dark:text-slate-100"
  >
    <h2
      class="text-xl font-extrabold tracking-tight text-[#071451] dark:text-blue-50"
    >
      {{ t('JRC_CONTACT_CENTER.ADMIN.CARDS.extensions.NAME') }}
    </h2>
    <p
      v-if="notice"
      role="status"
      class="rounded-lg bg-indigo-50 p-3 text-indigo-950"
    >
      {{ text(notice) }}
    </p>
    <div
      v-if="!failed && !loading"
      class="grid grid-cols-2 gap-3 md:grid-cols-3 lg:grid-cols-5"
    >
      <div
        v-for="[key, n, icon, color] in stats"
        :key="key"
        class="flex min-w-0 first:col-span-2 md:first:col-span-1 items-center gap-3 rounded-xl border border-indigo-100 bg-gradient-to-br from-white to-indigo-50/60 px-3 py-3 shadow-sm dark:border-slate-700 dark:from-slate-900 dark:to-slate-800"
      >
        <span
          :class="color"
          class="flex size-10 shrink-0 items-center justify-center rounded-full bg-white shadow-sm dark:bg-slate-800"
        >
          <span class="size-5" :class="icon" />
        </span>
        <div>
          <div class="text-xs font-semibold">{{ text(key) }}</div>
          <strong class="text-2xl tabular-nums">{{ n }}</strong>
        </div>
      </div>
    </div>
    <div class="flex flex-wrap items-center gap-2">
      <template v-if="writable">
        <button
          type="button"
          data-publish-open
          class="inline-flex min-h-10 items-center gap-2 rounded-lg bg-gradient-to-r from-indigo-600 to-violet-700 px-4 font-semibold text-white shadow-md hover:brightness-110"
          @click="launch('new')"
        >
          <span class="i-lucide-plus size-4" />{{ text('NEW') }}
        </button>
        <button type="button" :class="secondary" @click="launch('edit')">
          <span class="i-lucide-pencil size-4" />{{ text('EDIT') }}
        </button>
        <button type="button" :class="secondary" @click="launch('history')">
          <span class="i-lucide-history size-4" />{{ text('HISTORY') }}
        </button>
        <button
          type="button"
          data-trunks
          :class="secondary"
          @click="launch('trunks')"
        >
          <span class="i-lucide-network size-4" />
          {{ t('JRC_CONTACT_CENTER.BRD_TOOLS.TRUNKS') }}
        </button>
        <PabxPublication
          ref="publication"
          @removed="emit('retry')"
          :account-id="accountId"
          resource="extensions"
        >
          <template #extensions="{ flow }">
            <ExtensionDialog :flow="flow" :mode="mode" :target="target" />
          </template>
        </PabxPublication>
      </template>
      <label
        class="relative ml-auto min-w-0 flex-1 basis-full sm:basis-60 lg:max-w-sm"
      >
        <span
          class="i-lucide-search absolute left-3 top-3 size-4 text-slate-500"
        />
        <input
          v-model="query"
          type="search"
          maxlength="100"
          :placeholder="text('SEARCH')"
          :aria-label="text('SEARCH')"
          class="!m-0 !h-10 !w-full !rounded-lg !border !border-solid !border-indigo-100 !bg-white !pl-9 !text-sm dark:!border-slate-700 dark:!bg-slate-900"
        />
      </label>
      <select
        v-model="filter"
        :aria-label="text('FILTER')"
        class="!m-0 !h-10 !w-auto !rounded-lg !border !border-solid !border-indigo-100 !bg-white !text-sm dark:!border-slate-700 dark:!bg-slate-900"
      >
        <option
          v-for="key in ['ALL', 'ACTIVE', 'INACTIVE']"
          :key="key"
          :value="key"
        >
          {{ text(key) }}
        </option>
      </select>
    </div>
    <div
      class="overflow-hidden rounded-xl border border-indigo-100 bg-white shadow-sm dark:border-slate-700 dark:bg-slate-900"
    >
      <div v-if="failed" role="alert" class="p-5">
        {{ text('ERROR') }}
        <button type="button" :class="secondary" @click="$emit('retry')">
          {{ text('RETRY') }}
        </button>
      </div>
      <p v-else-if="loading" role="status" class="p-5">{{ text('LOADING') }}</p>
      <template v-else>
        <div class="overflow-x-auto">
          <table
            class="block sm:table w-full whitespace-nowrap text-left text-sm"
          >
            <thead
              class="hidden sm:table-header-group bg-indigo-50/80 text-xs dark:bg-slate-800"
            >
              <tr>
                <th
                  class="px-5 py-3"
                  :aria-sort="reverse ? 'descending' : 'ascending'"
                >
                  <button
                    type="button"
                    :title="text('SORT')"
                    class="inline-flex items-center gap-2"
                    @click="reverse = !reverse"
                  >
                    {{ text('NUMBER')
                    }}<span class="i-lucide-arrow-up-down size-3" />
                  </button>
                </th>
                <th
                  v-for="key in ['AGENT', 'CREDENTIAL', 'ACCESS']"
                  :key="key"
                  class="px-4 py-3"
                >
                  {{ text(key) }}
                </th>
                <th v-if="writable" class="px-4 py-3 text-center">
                  {{ text('ACTIONS') }}
                </th>
              </tr>
            </thead>
            <tbody class="block sm:table-row-group">
              <tr
                v-for="row in visible"
                data-resource-row
                :key="row.id"
                class="relative grid grid-cols-2 items-center gap-y-2 p-3 sm:table-row sm:p-0 border-t border-indigo-50 hover:bg-blue-50/50 dark:border-slate-800 dark:hover:bg-slate-800"
              >
                <td class="sm:px-5 sm:py-3 font-semibold tabular-nums">
                  <span
                    class="i-lucide-phone mr-3 size-4 align-middle text-indigo-600 dark:text-indigo-300"
                  />{{ row.extension }}
                </td>
                <td class="row-start-2 truncate sm:px-4 sm:py-3">
                  {{ row.name }}
                </td>
                <td class="row-start-3 col-span-2 sm:px-4 sm:py-3">
                  <span class="sm:hidden">{{ text('CREDENTIAL') }} · </span
                  ><span
                    class="inline-flex items-center gap-1.5 text-xs font-medium"
                    ><span
                      class="size-4"
                      :class="
                        row.configured
                          ? 'i-lucide-shield-check text-indigo-500'
                          : 'i-lucide-clock text-amber-600'
                      "
                    />{{ text(row.configured ? 'YES' : 'NO') }}</span
                  >
                </td>
                <td
                  class="row-start-2 col-start-2 text-right sm:text-left sm:px-4 sm:py-3"
                >
                  <span
                    class="inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-xs font-semibold"
                    :class="
                      row.enabled
                        ? 'bg-emerald-50 text-emerald-800'
                        : 'bg-amber-50 text-amber-900'
                    "
                    ><span class="size-1.5 rounded-full bg-current" />{{
                      text(row.enabled ? 'ACTIVE' : 'INACTIVE')
                    }}</span
                  >
                </td>
                <td
                  v-if="writable"
                  class="absolute right-2 top-1.5 sm:static sm:px-4 text-center"
                >
                  <button
                    type="button"
                    class="rounded-md p-2 text-indigo-600 hover:bg-indigo-50 dark:text-indigo-300"
                    :aria-label="text('EDIT') + ' ' + row.extension"
                    :title="text('EDIT')"
                    @click="launch('edit', row)"
                  >
                    <span class="i-lucide-pencil size-4" />
                  </button>
                  <button
                    v-for="action in [
                      row.enabled ? 'DISABLE' : 'ENABLE',
                      'REMOVE',
                    ]"
                    :key="action"
                    type="button"
                    :disabled="pending"
                    class="rounded-md p-2 hover:bg-indigo-50 disabled:opacity-50"
                    :class="
                      action === 'REMOVE'
                        ? 'text-red-600'
                        : row.enabled
                          ? 'text-amber-700'
                          : 'text-emerald-700'
                    "
                    :title="text(action)"
                    :aria-label="text(action) + ' ' + row.extension"
                    @click="ask(row, action)"
                  >
                    <span
                      class="size-4"
                      :class="
                        action === 'REMOVE'
                          ? 'i-lucide-trash-2'
                          : row.enabled
                            ? 'i-lucide-circle-pause'
                            : 'i-lucide-circle-play'
                      "
                    />
                  </button>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
        <p v-if="!visible.length" class="p-6 text-center">
          {{ text('EMPTY') }}
        </p>
        <footer
          v-else
          class="flex items-center justify-between gap-2 border-t border-indigo-100 px-4 py-2 text-xs dark:border-slate-700"
        >
          <span>{{
            text('PAGE', {
              first: start + 1,
              last: start + visible.length,
              total: results.length,
            })
          }}</span>
          <div class="flex items-center gap-2">
            <button
              type="button"
              :disabled="page === 1"
              :aria-label="text('PREV')"
              :class="secondary"
              @click="page--"
            >
              <span class="i-lucide-chevron-left size-4" />
            </button>
            <strong class="rounded-md bg-indigo-600 px-3 py-2 text-white">{{
              page
            }}</strong>
            <button
              type="button"
              :disabled="start + size >= results.length"
              :aria-label="text('NEXT')"
              :class="secondary"
              @click="page++"
            >
              <span class="i-lucide-chevron-right size-4" />
            </button>
          </div>
        </footer>
      </template>
    </div>
    <p class="text-xs text-slate-600 dark:text-slate-300">
      {{ text('LOCAL') }}
    </p>
  </section>
</template>
