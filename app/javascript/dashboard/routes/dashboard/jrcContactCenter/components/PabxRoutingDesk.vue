<script setup>
import { computed, nextTick, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import PabxPublicationFields from './PabxPublicationFields.vue';
import PabxResourceSync from './PabxResourceSync.vue';
import PabxCatalog from './PabxCatalog.vue';
import { numberRoute, routeIcons } from './pabxNumberRoute';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  flow: { type: Object, required: true },
  resource: { type: String, required: true },
});
const { t } = useI18n();
const translate =
  scope =>
  (key, args = {}) =>
    t(`JRC_CONTACT_CENTER.${scope}.${key}`, args);
const text = translate('NUMBER_DESK');
const pub = translate('PABX_PUBLICATION');
const common = translate('EXTENSION_DESK');
const menu = translate('IVR_DESK');
const ivr = computed(() => props.resource === 'ivr');
const caption = key => (ivr.value ? menu(key) : text(key));
const ui = props.flow;
const panel = ref('');
const dialog = ref(null);
const current = ref(null);
const saving = ref(false);
const activeUnit = computed(() => ui.units.find(item => item.id === ui.unit));
const page = ref(1);
const query = ref('');
const kind = ref('');
const status = ref('');
const route = ref('');
const descending = ref(false);
const size = 10;
const types = ['queues', 'extensions', 'ivr', 'audio', 'hours', 'custom'];
const states = ['active', 'paused', 'inactive'];
const numberIcon = type => {
  if (type === '0800') return 'i-lucide-headset text-violet-700';
  if (type === '4004') return 'i-lucide-hash text-indigo-700';
  if (type === 'móvel' || type === 'movel')
    return 'i-lucide-smartphone text-green-700';
  return 'i-lucide-phone text-blue-700';
};
const field = 'flex min-w-0 flex-col gap-1.5 text-xs font-semibold';
const input =
  '!m-0 !h-10 !min-w-0 !w-full !rounded-lg !border !border-solid !border-slate-300 !bg-white !px-3 !text-sm !font-normal !text-slate-900 focus:!border-blue-600 disabled:!bg-slate-50 dark:!border-slate-600 dark:!bg-slate-800 dark:!text-white';
const button =
  'inline-flex min-h-10 items-center justify-center gap-2 rounded-lg border border-blue-100 bg-white px-4 text-sm font-semibold text-blue-800 shadow-sm hover:bg-blue-50 disabled:opacity-50 dark:border-slate-700 dark:bg-slate-800 dark:text-blue-100';
const primary =
  'inline-flex min-h-10 items-center justify-center gap-2 rounded-lg bg-gradient-to-b from-blue-600 to-blue-700 px-4 text-sm font-semibold text-white shadow-md disabled:opacity-50';
const directory = ref(null);
const localView = ref(false);
const editIssue = ref(false);
const refreshKey = ref(0);
const added = ref(false);
const catalog = translate('PABX_CATALOG');
const choices = computed(() => {
  const result = { ...ui.options?.choices, unavailable: {} };
  [
    ['hours', 'times'],
    ['custom', 'custom_groups'],
  ].forEach(([type, key]) => {
    const list = directory.value?.[key];
    if (list?.state !== 'ok') return;
    // An observation may restrict the editor. Only server-issued options can be submitted.
    const allowed = (result[type] || []).filter(
      item =>
        !item.routing_catalog ||
        list.items.some(
          row =>
            row.configured &&
            row.id === String(item.external_id) &&
            row.name === item.name
        )
    );
    result[type] = allowed.map(item =>
      item.routing_catalog ? item : { ...item, label: catalog('ROUTE_LEGACY') }
    );
    result.unavailable[type] = list.items.filter(
      row =>
        !allowed.some(
          item =>
            item.routing_catalog === key && String(item.external_id) === row.id
        )
    );
  });
  return result;
});
const targets = type =>
  types.includes(type)
    ? (choices.value[type] || []).filter(
        x => x.external_id && (type !== 'audio' || x.kind === 'aud')
      )
    : [];
const writable = computed(() => !!ui.options && !ui.options.readOnly);
const selected = computed(() =>
  targets(ui.draft.destination).find(x => x.id === ui.draft.target)
);
const audioNames = computed(
  () =>
    new Map(
      (ui.options?.readOnly ? choices.value.audio || [] : targets('audio')).map(
        audio => [String(audio.external_id), audio.name]
      )
    )
);
const rows = computed(() => {
  if (ivr.value)
    return (choices.value.ivr || []).map(row => ({
      ...row,
      sound:
        audioNames.value.get(String(row.audio_id)) ||
        row.audio_label ||
        (row.audio_id ? '#' + row.audio_id : '—'),
    }));
  return (choices.value.numbers || []).map(row => {
    const linked = targets(row.destination).find(x => x.id === row.target);
    const destination = numberRoute(row);
    return {
      ...row,
      kind: destination,
      route: linked ? text(row.destination) + ' · ' + linked.name : '',
      routeLabel: destination ? text(destination) : '',
      state: states.includes(row.status_code) ? row.status_code : '',
    };
  });
});
const categories = computed(() => [
  ...new Set(rows.value.map(x => x.category).filter(Boolean)),
]);
const stats = computed(() => {
  const data = rows.value;
  const count = key =>
    data.every(x => x.state) ? data.filter(x => x.state === key).length : '—';
  const linked = data.filter(x => x.route).length;
  return [
    ['TOTAL', data.length, 'i-lucide-phone', 'bg-blue-50 text-blue-700'],
    [
      'ACTIVE',
      count('active'),
      'i-lucide-circle-check',
      'bg-emerald-50 text-emerald-700',
    ],
    [
      'PAUSED',
      count('paused'),
      'i-lucide-circle-pause',
      'bg-amber-50 text-amber-600',
    ],
    [
      'INACTIVE',
      count('inactive'),
      'i-lucide-circle-x',
      'bg-red-50 text-red-600',
    ],
    ['LINKED', linked, 'i-lucide-link', 'bg-sky-50 text-sky-700'],
    [
      'OTHER',
      data.length - linked,
      'i-lucide-unlink',
      'bg-indigo-50 text-indigo-700',
    ],
  ];
});
const normalize = x =>
  String(x || '')
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase();
const filtered = computed(() => {
  const q = normalize(query.value.trim());
  return rows.value
    .filter(
      row =>
        (!kind.value || row.category === kind.value) &&
        (!status.value || row.state === status.value) &&
        (!route.value || row.kind === route.value) &&
        normalize(
          [
            row.name,
            row.external_id,
            row.description,
            row.route,
            row.routeLabel,
            row.sound,
          ].join(' ')
        ).includes(q)
    )
    .sort(
      (a, b) =>
        String(a.name).localeCompare(String(b.name), 'pt-BR', {
          numeric: true,
        }) * (descending.value ? -1 : 1)
    );
});
const start = computed(() => (page.value - 1) * size);
const visible = computed(() =>
  filtered.value.slice(start.value, start.value + size)
);
const locked = computed(() => !!ui.busy || !!ui.review);
const deleting = computed(() => panel.value === 'DELETE');
const editing = computed(
  () => panel.value === 'EDIT' || (ivr.value && panel.value === 'NEW')
);
const valid = computed(() => {
  if (deleting.value)
    return (
      !!current.value?.catalog_revision &&
      ui.draft.confirm_id === String(current.value.external_id)
    );
  if (ivr.value) {
    const keys = (ui.draft.routes || []).map(row => String(row.key));
    return (
      editing.value &&
      keys.length > 0 &&
      keys.length <= 11 &&
      keys.every(key => /^(?:[0-9]|99)$/.test(key)) &&
      new Set(keys).size === keys.length &&
      ui.draft.routes.every(
        routeEntry =>
          routeEntry.type === 'hangup' ||
          (routeEntry.type &&
            targets(routeEntry.type).some(
              item => item.id === routeEntry.target
            ))
      )
    );
  }
  return (
    !!current.value && current.value.id === ui.draft.source && !!selected.value
  );
});
function clear() {
  query.value = '';
  status.value = '';
  kind.value = '';
  route.value = '';
  page.value = 1;
}
watch([query, status, kind, route, descending], () => {
  page.value = 1;
});
watch(
  () => ui.units,
  units => {
    if (units.length === 1 && !ui.unit) {
      ui.unit = units[0].id;
      ui.load();
    }
  }
);
watch([() => ui.unit, () => props.accountId, () => props.resource], () => {
  directory.value = null;
  localView.value = false;
  added.value = false;
  editIssue.value = false;
  clear();
});
onMounted(() => ui.load());
function reload() {
  clear();
  editIssue.value = false;
  ui.load();
}
function refreshDesk() {
  refreshKey.value += 1;
  directory.value = null;
  reload();
}
async function open(mode, row = null) {
  if (ui.busy || saving.value || panel.value || !writable.value) return;
  added.value = false;
  current.value = row;
  ui.edit();
  if (mode === 'DELETE') {
    ui.draft = {
      remove: true,
      source: row.id,
      catalog_revision: row.catalog_revision,
      confirm_id: '',
    };
  } else if (row && !ivr.value) {
    ui.draft = {
      source: row.id,
      name: row.description || '',
      destination: row.destination || '',
      target: row.target || '',
    };
  } else ui.draft = {};
  panel.value = mode;
  ui.message = '';
  await nextTick();
  dialog.value?.showModal();
  if (dialog.value) dialog.value.scrollTop = 0;
}
async function editRemote({ row, unitId, imported }) {
  if (!writable.value || ui.unit !== unitId || ui.busy || panel.value) return;
  const account = props.accountId;
  const resource = props.resource;
  editIssue.value = false;
  if (imported) await ui.load();
  if (
    account !== props.accountId ||
    resource !== props.resource ||
    ui.unit !== unitId ||
    !writable.value
  )
    return;
  const matches = rows.value.filter(
    item => String(item.external_id) === String(row.id)
  );
  if (matches.length !== 1 || !matches[0].id || matches[0].name !== row.name) {
    editIssue.value = true;
    return;
  }
  open('EDIT', matches[0]);
}
function close() {
  if (saving.value || ui.busy) return;
  const refresh = panel.value === 'NEW' || ui.receipt || ui.message;
  dialog.value.close();
  panel.value = '';
  current.value = null;
  ui.edit();
  ui.draft = {};
  if (refresh) refreshDesk();
}
function review() {
  if (locked.value || !valid.value) return;
  ui.submit('review');
}
</script>

<template>
  <div
    class="min-w-0 space-y-4 text-sm"
    :data-number-desk="!ivr || undefined"
    :data-ivr-desk="ivr || undefined"
    :data-brd-publication="ivr || undefined"
  >
    <div class="flex flex-wrap items-center gap-2">
      <h2 class="m-0 mr-3 text-lg font-bold">{{ caption('TITLE') }}</h2>
      <label
        v-if="ui.units.length"
        class="flex min-w-0 flex-wrap items-center gap-2 font-semibold"
      >
        {{ common('UNIT') }}
        <select
          v-model="ui.unit"
          :data-number-unit="!ivr || undefined"
          :data-publish-unit="ivr || undefined"
          :disabled="saving || !!ui.busy || !!panel"
          class="!m-0 !h-10 !w-auto !max-w-full !rounded-lg !border !border-blue-100 !bg-white !text-sm dark:!bg-slate-800"
          @change="reload"
        >
          <option value="" disabled>{{ pub('CHOOSE') }}</option>
          <option v-for="unit in ui.units" :key="unit.id" :value="unit.id">
            {{ unit.name }}
          </option>
        </select>
      </label>
      <button
        v-if="localView || !ui.options"
        type="button"
        class="ml-auto rounded-lg p-2 text-blue-700 dark:text-blue-300"
        :aria-label="caption('RELOAD')"
        :title="caption('RELOAD')"
        :disabled="saving || !!ui.busy"
        @click="refreshDesk"
      >
        <span class="i-lucide-refresh-cw size-4" />
      </button>
    </div>
    <div
      v-if="ui.options && !panel"
      class="flex flex-wrap justify-end gap-2"
      :inert="saving"
    >
      <button
        type="button"
        data-show-local
        :class="button"
        @click="
          localView = !localView;
          editIssue = false;
        "
      >
        <span
          :class="localView ? 'i-lucide-arrow-left' : 'i-lucide-database'"
          class="size-4"
        />
        {{ catalog(localView ? 'RETURN' : 'SHOW_LOCAL') }}
      </button>
      <button
        v-if="writable"
        type="button"
        :class="button"
        class="mr-auto"
        @click="open('HISTORY')"
      >
        <span class="i-lucide-history size-4" />{{ text('HISTORY') }}
      </button>
      <button
        v-if="writable"
        type="button"
        :class="primary"
        :disabled="!!ui.busy"
        :data-publish-open="ivr || undefined"
        @click="open('NEW')"
      >
        <span class="i-lucide-plus size-4" />{{
          ivr ? caption('NEW') : catalog('ADD_NUMBER')
        }}
      </button>
    </div>
    <p
      v-if="added"
      role="status"
      class="font-semibold text-emerald-700 dark:text-emerald-300"
    >
      {{ catalog('ADDED') }}
    </p>
    <p
      v-if="editIssue"
      role="alert"
      class="rounded-xl bg-amber-50 p-3 text-amber-900"
    >
      {{ catalog('UNMATCHED') }}
    </p>
    <PabxCatalog
      v-if="activeUnit && (ui.options || ui.busy)"
      v-show="!panel && !localView"
      :key="activeUnit.id + '-' + refreshKey"
      unified
      :editable="writable"
      :choices="choices"
      :fixed-resource="resource"
      :active-unit="activeUnit"
      :account-id="accountId"
      can-administer
      @edit="editRemote"
      @saving="saving = $event"
      @changed="reload"
      @directories="directory = $event"
    />
    <div
      v-if="localView && ui.options && !ivr"
      class="grid grid-cols-2 gap-2 md:grid-cols-3 lg:grid-cols-6"
    >
      <div
        v-for="[key, n, icon, color] in stats"
        :key="key"
        class="flex items-center gap-2 rounded-xl border border-blue-100 bg-gradient-to-b from-white to-blue-50/70 p-3 shadow-sm dark:border-slate-700 dark:from-slate-800 dark:to-slate-900"
      >
        <span
          :class="color"
          class="inline-flex size-9 shrink-0 items-center justify-center rounded-full"
        >
          <span :class="icon" class="size-5" />
        </span>
        <div>
          <span class="block text-xs font-semibold">{{ text(key) }}</span
          ><strong class="text-xl tabular-nums">{{ n }}</strong>
        </div>
      </div>
    </div>
    <div
      v-if="
        !panel && (localView || !ui.options || ui.message || ui.catalogIssue)
      "
      :inert="saving"
      class="space-y-3 rounded-2xl border border-blue-100 bg-white p-3 shadow-sm dark:border-slate-700 dark:bg-slate-900"
    >
      <p
        v-if="!panel && ui.catalogIssue"
        role="alert"
        class="rounded-lg bg-amber-50 p-3 text-amber-900"
      >
        {{ t('JRC_CONTACT_CENTER.PABX_CATALOG.' + ui.catalogIssue) }}
      </p>
      <p
        v-else-if="!panel && ui.message"
        role="status"
        class="rounded-lg bg-amber-50 p-3 text-amber-900"
      >
        {{ pub(ui.message) }}
      </p>
      <p v-else-if="!panel && ui.busy" role="status">{{ pub('READING') }}</p>
      <p v-else-if="!ui.unit">{{ caption('SELECT') }}</p>
      <template v-if="localView && ui.options">
        <div
          class="grid items-center gap-2"
          :class="
            ivr
              ? 'grid-cols-[1fr_auto]'
              : 'sm:grid-cols-2 lg:grid-cols-[2fr_1fr_1fr_1fr_auto]'
          "
        >
          <input
            v-model="query"
            type="search"
            :class="input"
            :placeholder="caption('SEARCH')"
            :aria-label="caption('SEARCH')"
            maxlength="100"
          />
          <template v-if="!ivr">
            <select v-model="kind" :class="input" :aria-label="text('KIND')">
              <option value="">{{ text('ALL_TYPES') }}</option>
              <option v-for="item in categories" :key="item" :value="item">
                {{ item }}
              </option>
            </select>
            <select
              v-model="status"
              :class="input"
              :aria-label="text('STATUS')"
            >
              <option value="">{{ text('ALL_STATES') }}</option>
              <option v-for="key in states" :key="key" :value="key">
                {{ text(key) }}
              </option>
            </select>
            <select v-model="route" :class="input" :aria-label="text('DEST')">
              <option value="">{{ text('ALL_ROUTES') }}</option>
              <option v-for="key in types" :key="key" :value="key">
                {{ text(key) }}
              </option>
            </select>
          </template>
          <button type="button" :class="button" @click="clear">
            <span class="i-lucide-filter-x size-4" />{{ text('RESET') }}
          </button>
        </div>
        <table
          v-if="visible.length"
          class="block w-full table-fixed border-separate border-spacing-0 text-left text-xs lg:table"
        >
          <thead
            class="hidden bg-blue-50 text-blue-950 lg:table-header-group dark:bg-blue-950 dark:text-blue-100"
          >
            <tr>
              <th
                class="w-[25%] rounded-l-lg p-3"
                :aria-sort="descending ? 'descending' : 'ascending'"
              >
                <button
                  type="button"
                  :title="caption('SORT')"
                  @click="descending = !descending"
                >
                  {{ caption('NUMBER') }}
                  <span class="i-lucide-arrow-up-down size-3" />
                </button>
              </th>
              <th
                v-for="key in ivr
                  ? ['SOUND', 'REPEAT', 'DDR']
                  : ['DESC', 'ROUTE']"
                :key="key"
                class="p-2"
              >
                {{ caption(key) }}
              </th>
              <th v-if="writable" class="w-28 rounded-r-lg text-center">
                {{ text('ACTIONS') }}
              </th>
            </tr>
          </thead>
          <tbody class="block lg:table-row-group">
            <tr
              v-for="row in visible"
              :key="row.id"
              data-resource-row
              class="relative grid grid-cols-2 items-center gap-1 border-b border-blue-100 py-3 hover:bg-blue-50/50 lg:table-row dark:border-slate-700 dark:hover:bg-slate-800"
            >
              <td
                class="col-span-2 break-words pr-20 font-semibold text-blue-950 lg:border-b lg:border-blue-100 lg:px-3 lg:py-3 dark:text-blue-100 dark:lg:border-slate-700"
              >
                <span
                  class="mr-2 inline-block size-4 align-middle"
                  :class="
                    ivr
                      ? 'i-lucide-network text-blue-700'
                      : numberIcon(row.category)
                  "
                />
                {{ row.name }}
                <span
                  class="ml-1 text-xs font-normal text-slate-500 dark:text-slate-300"
                  >#{{ row.external_id }}</span
                >
              </td>
              <template v-if="ivr">
                <td
                  class="col-span-2 break-words lg:border-b lg:border-blue-100 lg:p-2 dark:lg:border-slate-700"
                >
                  <span
                    class="i-lucide-volume-2 mr-1 size-4 align-middle text-blue-600"
                  />{{ row.sound }}
                </td>
                <td
                  class="lg:border-b lg:border-blue-100 lg:p-2 dark:lg:border-slate-700"
                >
                  <span class="mr-1 lg:hidden">{{ menu('REPEAT') }}</span
                  >{{ row.repeat ?? '—' }}
                </td>
                <td
                  class="lg:border-b lg:border-blue-100 lg:p-2 dark:lg:border-slate-700"
                >
                  <span class="mr-1 lg:hidden">{{ menu('DDR') }}</span
                  >{{
                    String(row.ddr) === '1'
                      ? pub('V_yes')
                      : String(row.ddr) === '0'
                        ? pub('V_no')
                        : '—'
                  }}
                </td>
              </template>
              <template v-else>
                <td
                  class="col-span-2 break-words lg:border-b lg:border-blue-100 lg:p-2 dark:lg:border-slate-700"
                >
                  {{ row.description || '—' }}
                </td>
                <td
                  class="break-words lg:border-b lg:border-blue-100 lg:p-2 dark:lg:border-slate-700"
                >
                  <span
                    v-if="row.routeLabel"
                    class="mr-1 size-4 align-middle text-blue-700"
                    :class="routeIcons[row.kind]"
                  />{{ row.route || row.routeLabel || '—' }}
                </td>
              </template>
              <td
                v-if="writable"
                class="absolute right-1 top-0 text-center lg:static lg:border-b lg:border-blue-100 dark:lg:border-slate-700"
              >
                <button
                  type="button"
                  :data-number-edit="!ivr || undefined"
                  :data-ivr-edit="ivr || undefined"
                  class="rounded-lg p-2 text-blue-700 hover:bg-blue-100 dark:text-blue-300"
                  :aria-label="
                    caption('EDIT') + ' ' + row.name + ' #' + row.external_id
                  "
                  :title="caption('EDIT')"
                  @click="open('EDIT', row)"
                >
                  <span class="i-lucide-pencil size-4" />
                </button>
                <button
                  v-if="row.catalog_revision"
                  type="button"
                  class="rounded-lg p-2 text-red-700 hover:bg-red-50 dark:text-red-300"
                  data-catalog-delete
                  :title="pub('delete')"
                  :aria-label="
                    pub('delete') + ' ' + row.name + ' #' + row.external_id
                  "
                  @click="open('DELETE', row)"
                >
                  <span class="i-lucide-trash-2 size-4" />
                </button>
              </td>
            </tr>
          </tbody>
        </table>
        <p v-else class="py-5 text-center">
          {{ rows.length ? text('NONE') : caption('EMPTY') }}
        </p>
        <footer
          v-if="filtered.length"
          class="flex flex-wrap items-center justify-between gap-2 text-xs"
        >
          {{
            text('PAGE', {
              start: start + 1,
              end: start + visible.length,
              total: filtered.length,
            })
          }}
          <div class="flex items-center gap-2">
            <button
              type="button"
              :disabled="page === 1"
              :aria-label="common('PREV')"
              class="p-2 disabled:opacity-40"
              @click="page--"
            >
              <span class="i-lucide-chevron-left size-4" />
            </button>
            <strong class="rounded-lg bg-blue-700 px-3 py-2 text-white">{{
              page
            }}</strong>
            <button
              type="button"
              :disabled="start + size >= filtered.length"
              :aria-label="common('NEXT')"
              class="p-2 disabled:opacity-40"
              @click="page++"
            >
              <span class="i-lucide-chevron-right size-4" />
            </button>
          </div>
        </footer>
        <p v-if="!ivr" class="text-xs text-slate-500 dark:text-slate-300">
          {{ text('ID_NOTE') }}
        </p>
      </template>
    </div>

    <dialog
      v-if="panel"
      ref="dialog"
      aria-labelledby="number-title"
      class="fixed inset-0 m-auto max-h-[92dvh] w-[94vw] max-w-4xl overflow-y-auto rounded-2xl border border-blue-100 bg-white p-0 text-sm text-[#0b2050] shadow-2xl backdrop:bg-[#071747]/45 backdrop:backdrop-blur-sm dark:border-slate-700 dark:bg-slate-900 dark:text-white"
      @cancel.prevent="close"
    >
      <header
        class="flex items-center gap-3 border-b border-blue-100 bg-gradient-to-r from-blue-50 to-white p-5 dark:from-blue-950 dark:to-slate-900"
      >
        <span
          class="flex size-11 shrink-0 items-center justify-center rounded-xl bg-gradient-to-br from-blue-500 to-blue-800 text-white shadow-md"
          ><span
            :class="ivr ? 'i-lucide-network' : 'i-lucide-phone'"
            class="size-6"
        /></span>
        <div>
          <h2 id="number-title" class="m-0 text-xl font-bold">
            {{
              deleting
                ? menu(ivr ? 'DELETE_IVR' : 'DELETE_NUMBER')
                : editing
                  ? caption(panel)
                  : panel === 'NEW'
                    ? catalog('ADD_NUMBER')
                    : text(panel)
            }}
          </h2>
          <p v-if="!ivr && !deleting && current" class="text-xs">
            {{ text('INFO') }}
          </p>
        </div>
        <button
          type="button"
          class="ml-auto rounded-lg p-2 hover:bg-blue-100"
          :disabled="saving || !!ui.busy"
          :aria-label="pub('CLOSE')"
          @click="close"
        >
          <span class="i-lucide-x size-5" />
        </button>
      </header>
      <div class="space-y-4 p-5">
        <p
          v-if="ui.message && (deleting || editing)"
          role="alert"
          class="rounded-xl bg-amber-50 p-3 text-amber-900"
        >
          {{ pub(ui.message) }}
        </p>
        <div
          v-if="ui.receipt"
          role="status"
          class="rounded-xl bg-blue-50 p-4 text-blue-900"
        >
          <strong>{{ pub(ui.receipt.state) }} · #{{ ui.receipt.id }}</strong>
          <p>
            {{
              pub(ui.receipt.state === 'confirmed' ? 'CHECKED' : 'CHECK_NOTE')
            }}
          </p>
        </div>
        <template v-else-if="!ivr && panel === 'NEW'">
          <p class="rounded-xl bg-blue-50 p-3 text-blue-900">
            {{ text('IMPORT_NOTE') }}
          </p>
          <PabxResourceSync
            :account-id="accountId"
            :resource="resource"
            adding
            :active-unit="activeUnit"
            :initial-unit="ui.unit"
            auto-consult
            @saved="
              added = true;
              close();
            "
            @saving="saving = $event"
          />
        </template>
        <template v-else-if="panel === 'HISTORY'">
          <p v-if="ui.message" role="alert">{{ pub(ui.message) }}</p>
          <p v-if="!ui.options?.history?.length">{{ common('NO_HISTORY') }}</p>
          <div
            v-for="item in ui.options?.history"
            :key="item.id"
            class="flex flex-wrap items-center gap-3 border-b py-3"
          >
            <span
              >#{{ item.id }} ·
              {{ new Date(item.at).toLocaleString('pt-BR') }} ·
              {{ pub(item.state) }}</span
            >
            <button
              v-if="['uncertain', 'sending', 'accepted'].includes(item.state)"
              type="button"
              :class="button"
              :disabled="locked"
              @click="ui.submit('check', item)"
            >
              {{ pub('CHECK') }}
            </button>
          </div>
        </template>
        <form
          v-else-if="deleting && ui.options"
          id="edit-did"
          class="space-y-4"
          @submit.prevent="review"
        >
          <div
            class="rounded-xl border border-red-200 bg-red-50 p-4 text-red-900"
          >
            <strong>{{
              menu('DELETE_RECORD', {
                name: current.name,
                id: current.external_id,
              })
            }}</strong>
            <p class="mt-1">
              {{
                menu('DELETE_WARNING', {
                  unit: ui.units.find(item => item.id === ui.unit)?.name,
                })
              }}
            </p>
          </div>
          <label :class="field"
            >{{ menu('TYPE_ID', { id: current.external_id }) }}
            <input
              v-model.trim="ui.draft.confirm_id"
              :disabled="locked"
              :class="input"
              required
              autocomplete="off"
              inputmode="numeric"
              data-delete-id
            />
          </label>
        </form>
        <form
          v-else-if="ivr && editing && ui.options"
          id="edit-did"
          @submit.prevent="review"
        >
          <fieldset :disabled="locked" class="m-0 min-w-0 border-0 p-0">
            <PabxPublicationFields
              lock-source
              :model-value="ui.draft"
              :initial-source="current?.id"
              resource="ivr"
              :choices="choices"
              @update:model-value="ui.draft = $event"
            />
          </fieldset>
        </form>
        <form
          v-else-if="current && ui.options"
          id="edit-did"
          class="space-y-5"
          @submit.prevent="review"
        >
          <fieldset
            :disabled="locked"
            class="m-0 grid min-w-0 gap-4 border-0 p-0 sm:grid-cols-6"
          >
            <label :class="field" class="sm:col-span-3">
              {{ text('DID')
              }}<input
                :value="current.name + '  #' + current.external_id"
                readonly
                :class="input"
            /></label>
            <label :class="field" class="sm:col-span-3">
              {{ text('DESC')
              }}<input
                v-model.trim="ui.draft.name"
                data-number-description
                maxlength="80"
                :class="input"
                :placeholder="text('ORIGINAL')"
            /></label>
            <label :class="field" class="sm:col-span-2">
              {{ text('KIND')
              }}<input
                class="capitalize"
                :value="current.category || text('UNKNOWN')"
                disabled
                :class="input"
            /></label>
            <label :class="field" class="sm:col-span-2">
              {{ text('ROUTE_TYPE')
              }}<input
                :value="current.routeLabel || text('UNKNOWN')"
                disabled
                :class="input"
            /></label>
            <div :class="field" class="sm:col-span-2">
              <span>{{ text('STATUS') }}</span>
              <div
                class="flex h-10 items-center gap-2 rounded-lg border border-slate-200 px-3"
              >
                <span
                  class="size-2 rounded-full"
                  :class="{
                    'bg-emerald-500': current.state === 'active',
                    'bg-amber-500': current.state === 'paused',
                    'bg-red-500': current.state === 'inactive',
                    'bg-slate-400': !current.state,
                  }"
                />{{ current.state ? text(current.state) : text('UNKNOWN') }}
              </div>
            </div>
          </fieldset>
          <section class="space-y-3 border-t border-blue-100 pt-4">
            <h3 class="flex items-center gap-2 text-base font-bold">
              <span class="i-lucide-workflow size-5 text-blue-700" />{{
                text('ROUTING')
              }}
            </h3>
            <p
              v-if="current.routeLabel"
              class="mb-3 text-xs text-slate-600 dark:text-slate-300"
            >
              {{
                text('CURRENT_ROUTE', {
                  target: current.route || current.routeLabel,
                })
              }}
            </p>
            <div class="grid gap-4 sm:grid-cols-2">
              <label :class="field"
                >{{ text('DEST') }} *<select
                  v-model="ui.draft.destination"
                  data-destination
                  required
                  :disabled="locked"
                  :class="input"
                  @change="ui.draft.target = ''"
                >
                  <option value="" disabled>{{ pub('CHOOSE') }}</option>
                  <option v-for="type in types" :key="type" :value="type">
                    {{ text(type) }}
                  </option>
                </select></label
              >
              <label :class="field"
                >{{ text(ui.draft.destination || 'TARGET') }} *<select
                  v-model="ui.draft.target"
                  data-target
                  required
                  :class="input"
                  :disabled="locked || !ui.draft.destination"
                >
                  <option value="" disabled>{{ pub('CHOOSE') }}</option>
                  <option
                    v-for="item in targets(ui.draft.destination)"
                    :key="item.id"
                    :value="item.id"
                  >
                    {{ item.name }} {{ item.label }}
                  </option>
                  <option
                    v-for="item in choices.unavailable[ui.draft.destination]"
                    :key="'pending-' + item.id"
                    disabled
                    value=""
                  >
                    {{ catalog('ROUTE_DISABLED', item) }}
                  </option>
                </select>
              </label>
            </div>
            <p
              v-if="
                ui.draft.destination && !targets(ui.draft.destination).length
              "
              class="text-xs text-amber-800"
            >
              {{ text('NO_TARGET') }}
            </p>
          </section>
          <section class="space-y-3 border-t border-blue-100 pt-4">
            <h3 class="flex items-center gap-2 text-base font-bold">
              <span
                class="i-lucide-sliders-horizontal size-5 text-blue-700"
              />{{ text('ADVANCED') }}
            </h3>
            <div class="grid gap-3 sm:grid-cols-2 md:grid-cols-4">
              <div
                v-for="key in ['RECORD', 'CNAM', 'FORWARD', 'TIMEOUT']"
                :key="key"
                class="rounded-lg bg-slate-50 p-3 text-xs dark:bg-slate-800"
              >
                <strong>{{ text(key) }}</strong>
                <p
                  class="mt-2 flex items-center gap-1 text-slate-600 dark:text-slate-300"
                >
                  <span class="i-lucide-server size-4" />{{ text('MANAGED') }}
                </p>
              </div>
            </div>
            <p class="text-xs text-slate-600 dark:text-slate-300">
              {{ text('OFFSITE') }}
            </p>
          </section>
        </form>
        <label
          v-if="ui.review"
          data-publish-review
          class="flex items-start gap-2 rounded-lg bg-amber-50 p-3 text-amber-950"
        >
          <input
            v-model="ui.confirmed"
            type="checkbox"
            data-publish-consent
            :disabled="!!ui.busy"
          />
          <span>{{ deleting ? menu('DELETE_CONSENT') : pub('CONSENT') }}</span>
        </label>
        <p v-if="ui.busy" role="status">
          {{ pub(ui.busy === 'publish' ? 'SENDING' : 'READING') }}
        </p>
      </div>
      <footer
        class="flex flex-wrap justify-end gap-3 border-t border-blue-100 px-5 py-4"
      >
        <button
          type="button"
          :class="button"
          :disabled="!!ui.busy || saving"
          @click="close"
        >
          {{
            (editing || deleting) && !ui.receipt
              ? common('CANCEL')
              : pub('CLOSE')
          }}
        </button>
        <template v-if="(editing || deleting) && ui.options && !ui.receipt">
          <template v-if="ui.review">
            <button
              type="button"
              :class="button"
              :disabled="!!ui.busy"
              @click="ui.edit()"
            >
              {{ common('BACK') }}
            </button>
            <button
              type="button"
              data-send
              :class="
                deleting
                  ? 'rounded-lg bg-red-700 px-4 py-2 font-semibold text-white disabled:opacity-50'
                  : primary
              "
              :disabled="!ui.confirmed || !!ui.busy"
              @click="ui.submit('publish')"
            >
              <span class="i-lucide-check size-4" />{{
                deleting ? pub('delete') : menu('PUBLISH')
              }}
            </button>
          </template>
          <button
            v-else
            type="submit"
            form="edit-did"
            :disabled="!valid || locked"
            data-review-write
            :class="primary"
          >
            <span class="i-lucide-check size-4" />{{
              deleting ? menu('REVIEW_DELETE') : text('REVIEW')
            }}
          </button>
        </template>
      </footer>
    </dialog>
  </div>
</template>
