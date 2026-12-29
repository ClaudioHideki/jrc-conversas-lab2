<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { numberRoute, routeIcons } from './pabxNumberRoute';
import { usePabxCatalogLabel } from './usePabxCatalogLabel';
import PabxRemoteList from './PabxRemoteList.vue';
import PabxRoutingDirectory from './PabxRoutingDirectory.vue';
import BrdSimulation from './BrdSimulation.vue';
import { catalogError } from './pabxCatalogState';
import API from 'dashboard/api/jrcContactCenter';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  resource: { type: String, required: true },
  initialUnit: { type: [Number, String], default: '' },
  embedded: Boolean,
  unified: Boolean,
  adding: Boolean,
  editable: Boolean,
  choices: { type: Object, default: () => ({}) },
  autoConsult: Boolean,
  activeUnit: { type: Object, default: null },
});
const emit = defineEmits(['saving', 'saved', 'directories', 'edit', 'unit']);
const label = usePabxCatalogLabel();
const { t } = useI18n();
const routeLabels = computed(() => ({
  queues: t('JRC_CONTACT_CENTER.NUMBER_DESK.queues'),
  extensions: t('JRC_CONTACT_CENTER.NUMBER_DESK.extensions'),
  ivr: t('JRC_CONTACT_CENTER.NUMBER_DESK.ivr'),
  audio: t('JRC_CONTACT_CENTER.NUMBER_DESK.audio'),
  hours: t('JRC_CONTACT_CENTER.NUMBER_DESK.hours'),
  custom: t('JRC_CONTACT_CENTER.NUMBER_DESK.custom'),
}));
const numbers = computed(() => props.resource === 'numbers');
const units = ref([]);
const unit = ref('');
const snapshot = ref(null);
const extensionSummary = ref([]);
const page = ref(0);
const selected = ref([]);
const confirming = ref(false);
const editTarget = ref(null);
const confirmEdit = ref(null);
watch(unit, value => emit('unit', value));
const pending = ref(false);
const saving = ref(false);
const message = ref('');
const savedCount = ref(0);
const note = computed(
  () =>
    ({ audio: 'AUDIO_NOTE', extensions: 'EXT_NOTE', hours: 'HOURS_NOTE' })[
      props.resource
    ]
);
const chosenUnit = computed(
  () =>
    props.activeUnit?.name ||
    units.value.find(row => row.id === unit.value)?.name
);
const changes = computed(() =>
  (snapshot.value?.items || []).filter(row => row.revision)
);
const items = computed(() =>
  changes.value
    .filter(row => selected.value.includes(row.id))
    .map(({ id, revision }) => ({ id, revision }))
);
const busy = computed(() => pending.value || saving.value);
let version = 0;
let controller;

function details(row) {
  if (numbers.value) {
    const route = routeLabels.value[numberRoute(row)];
    if (!route) return t('JRC_CONTACT_CENTER.NUMBER_DESK.NO_ROUTE');
    return [route, row.route_name].filter(Boolean).join(' · ');
  }
  return [
    row.label,
    row.kind,
    row.audio_id && label('MENU_AUDIO', { id: row.audio_id }),
    row.timeout && label('WAIT', { time: row.timeout }),
    row.repeat && label('REPETITIONS', { count: row.repeat }),
    row.ddr && `DDR ${row.ddr}`,
    ...(row.options || []).map(
      option =>
        `${option.key} → ${option.type || option.redirect || '—'}${option.id ? ' #' + option.id : ''}`
    ),
    ...(row.periods || []).map(
      period =>
        `${label('DAYS', { days: period.days })} · ${period.start} – ${period.end}`
    ),
    row.periods?.length === 0 && label('EMPTY_PERIODS'),
  ]
    .filter(Boolean)
    .join(' · ');
}
function cancelEdit() {
  confirmEdit.value?.close();
  editTarget.value = null;
  confirming.value = false;
  selected.value = [];
}
function edit(row) {
  if (
    !props.editable ||
    busy.value ||
    selected.value.length ||
    confirming.value
  )
    return;
  if (row.status === 'same') {
    emit('edit', { row, unitId: unit.value });
  } else if (row.revision) {
    editTarget.value = row;
    selected.value = [row.id];
    confirming.value = true;
    confirmEdit.value.showModal();
  }
}
function reset() {
  version += 1;
  controller?.abort();
  pending.value = false;
  if (editTarget.value) cancelEdit();
  snapshot.value = null;
  extensionSummary.value = [];
  emit('directories', null);
  selected.value = [];
  message.value = '';
  confirming.value = false;
  savedCount.value = 0;
}
function showIssue(issue) {
  if (issue === 'DENIED') {
    units.value = [];
    unit.value = props.activeUnit?.id ?? '';
  }
  message.value = issue;
}
function handleError(error, fallback) {
  const status = error.response?.status;
  if ([401, 403, 404].includes(status)) showIssue('DENIED');
  else showIssue([409, 428].includes(status) ? 'STALE' : fallback);
}
// Display only authorized settings from the matching unit. The editor always
// obtains fresh options, independently of these optional presentation fields.
async function readSettings(request) {
  try {
    const { data } = await API.publicationOptions(
      props.accountId,
      'extensions',
      { unit_id: unit.value },
      controller.signal
    );
    if (
      version !== request ||
      !props.editable ||
      data.state !== 'ready' ||
      String(data.account_id) !== String(props.accountId) ||
      data.unit_id !== unit.value
    )
      return;
    extensionSummary.value = data.choices.extensions.map(
      ({ external_id, name, trunk, recording }) => ({
        external_id,
        name,
        recording,
        trunk: data.choices.trunks?.find(id => String(id) === String(trunk)),
      })
    );
  } catch {
    // Publication can be disabled even when the remote catalog is available.
  }
}
async function load(target = 0, count = 0) {
  reset();
  page.value = target;
  const request = version;
  pending.value = true;
  controller = new AbortController();
  const params = unit.value ? { unit_id: unit.value } : {};
  if (target) params.page = target;
  try {
    const { data } = await API.pabxEntries(
      props.accountId,
      props.resource,
      params,
      controller.signal
    );
    if (request !== version) return;
    const issue = catalogError(data, props.accountId, {
      unitId: unit.value,
      remote: !!target,
    });
    if (issue) {
      showIssue(issue);
      return;
    }
    if (!target) units.value = data.units;
    if (props.autoConsult && !unit.value && units.value.length === 1) {
      unit.value = units.value[0].id;
      await load(1);
      return;
    }
    snapshot.value =
      props.adding && target
        ? {
            ...data,
            items: data.items.filter(
              row => row.status === 'new' && row.revision
            ),
            missing: [],
          }
        : data;
    if (target && data.directories) emit('directories', data.directories);
    savedCount.value = count;
    if (
      target &&
      props.unified &&
      props.editable &&
      props.resource === 'extensions' &&
      data.items.some(item => item.status === 'same')
    )
      readSettings(request);
  } catch (error) {
    if (version === request) handleError(error, 'UNAVAILABLE');
  } finally {
    if (version === request) pending.value = false;
  }
}
async function save() {
  if (
    !confirming.value ||
    busy.value ||
    !items.value.length ||
    !unit.value ||
    !page.value
  )
    return;
  const request = version;
  const row = editTarget.value;
  if (
    row &&
    (!props.editable ||
      items.value.length !== 1 ||
      items.value[0].id !== row.id)
  )
    return;
  const payload = { unit_id: unit.value, page: page.value, items: items.value };
  saving.value = true;
  emit('saving', true);
  let count = 0;
  try {
    const { data } = await API.syncPabxEntries(
      props.accountId,
      props.resource,
      payload
    );
    if (request !== version) return;
    if (
      String(data.account_id) !== String(props.accountId) ||
      data.unit_id !== unit.value ||
      data.state !== 'saved' ||
      data.provider_applied !== false ||
      data.count !== payload.items.length
    ) {
      message.value = 'UNCERTAIN';
    } else {
      count = data.count;
    }
  } catch (error) {
    if (version === request) handleError(error, 'UNCERTAIN');
  } finally {
    if (version === request) {
      if (row) cancelEdit();
      snapshot.value = null;
      confirming.value = false;
      selected.value = [];
      saving.value = false;
      emit('saving', false);
    }
  }
  if (!count || request !== version) return;
  if (props.unified) {
    const refresh = load(page.value, count);
    const current = version;
    if (!row) emit('saved');
    await refresh;
    if (!row || version !== current) return;
    const matches = snapshot.value?.items.filter(
      item => item.id === row.id && item.status === 'same'
    );
    if (props.editable && matches?.length === 1) {
      emit('edit', { row: matches[0], unitId: unit.value, imported: true });
    } else {
      emit('saved');
      if (!message.value) message.value = 'STALE';
    }
    return;
  }
  emit('saved');
  if (props.activeUnit) {
    page.value = 0;
    savedCount.value = count;
  } else {
    load(0, count);
  }
}
watch(
  [() => props.accountId, () => props.resource, () => props.activeUnit?.id],
  () => {
    reset();
    page.value = 0;
    unit.value = props.activeUnit?.id ?? props.initialUnit;
    units.value = [];
    saving.value = false;
    if (props.autoConsult && unit.value) load(1);
    else if (!props.activeUnit) load();
  },
  { immediate: true }
);
onBeforeUnmount(reset);
</script>

<template>
  <div
    class="text-sm"
    :class="
      activeUnit && !adding
        ? 'contents [&>*:not(:first-child)]:w-full'
        : 'space-y-3'
    "
  >
    <div class="flex flex-wrap items-end gap-3">
      <label v-if="!activeUnit" class="min-w-0 grow font-semibold">
        <span>{{ label('UNIT') }}</span>
        <select
          v-model="unit"
          data-sync-unit
          :disabled="saving || confirming"
          class="mb-0 mt-1 w-full rounded-lg border border-blue-200 bg-white p-2 text-sm dark:border-blue-700 dark:bg-slate-900"
          @change="load(autoConsult ? 1 : 0)"
        >
          <option value="" disabled>{{ label('CHOOSE') }}</option>
          <option v-for="item in units" :key="item.id" :value="item.id">
            {{ item.name }}
          </option>
        </select>
      </label>
      <button
        v-if="!unified && !adding"
        type="button"
        data-local-list
        :disabled="busy || confirming || (embedded && !unit)"
        class="rounded-lg border border-blue-200 px-3 py-2 text-blue-700 dark:text-blue-200"
        @click="load()"
      >
        {{ label('LOCAL_LIST') }}
      </button>
      <button
        type="button"
        data-review
        :disabled="busy || confirming || (!unit && !message)"
        class="inline-flex items-center gap-2 rounded-lg bg-blue-700 px-4 py-2 font-semibold text-white disabled:opacity-50"
        @click="load(unit ? 1 : 0)"
      >
        <span class="i-lucide-cloud-download size-4" />
        {{ label(page && snapshot ? 'REFRESH' : 'CONSULT') }}
      </button>
      <button
        v-if="
          !unified && embedded && snapshot && unit && snapshot.unit_id === unit
        "
        type="button"
        :disabled="busy"
        data-close-sync
        class="rounded-lg px-2 py-2 font-semibold text-blue-700 hover:bg-blue-50 disabled:opacity-50 dark:text-blue-200 dark:hover:bg-blue-900"
        @click="reset"
      >
        {{ label('CLOSE') }}
      </button>
    </div>
    <p
      v-if="!unified && note"
      class="text-xs text-slate-600 dark:text-slate-300"
    >
      {{ label(note) }}
    </p>
    <p
      v-if="message"
      role="alert"
      class="rounded-lg bg-amber-50 p-3 text-amber-900"
    >
      {{ label(message) }}
    </p>
    <p v-if="pending" role="status">
      {{ label(page ? 'LOADING' : 'READING') }}
    </p>
    <p
      v-if="savedCount"
      role="status"
      class="font-semibold text-emerald-700 dark:text-emerald-300"
    >
      {{ label('IMPORTED') }} · {{ savedCount }}
    </p>
    <p v-if="snapshot && !activeUnit && !units.length">
      {{ label('NO_ACTIVE_UNIT') }}
    </p>
    <p
      v-else-if="
        autoConsult && !message && !pending && !unit && units.length > 1
      "
      role="status"
    >
      {{ label('UNIT_REQUIRED') }}
    </p>
    <template v-if="snapshot && unit && snapshot.unit_id === unit">
      <PabxRoutingDirectory
        v-if="page && snapshot.directories"
        :resource="resource"
        :directories="snapshot.directories"
      />
      <h4 v-if="resource === 'hours'" class="font-semibold">
        {{ label('ROUTE_SHIFTS') }}
      </h4>
      <BrdSimulation
        v-if="
          resource === 'ivr' &&
          !page &&
          snapshot.routing?.length + snapshot.items.length > 0
        "
        :menus="snapshot.items"
        :routing="snapshot.routing"
      />
      <div class="flex flex-wrap items-center justify-between gap-3">
        <strong
          v-if="page"
          data-pabx-connected
          role="status"
          class="text-emerald-700 dark:text-emerald-300"
        >
          {{
            label('READ_OK', {
              time: new Date(snapshot.observed_at).toLocaleString('pt-BR'),
            })
          }}
        </strong>
        <strong v-else>{{ label('LOCAL_LIST') }}</strong>
        <label
          v-if="changes.length && !unified"
          class="flex items-center gap-2"
        >
          <input
            type="checkbox"
            data-select-page
            :disabled="saving || confirming"
            :checked="selected.length === changes.length"
            @change="
              selected = $event.target.checked ? changes.map(row => row.id) : []
            "
          />
          {{ label('SELECT_ALL') }}
        </label>
      </div>
      <PabxRemoteList
        v-if="unified && page"
        v-model="selected"
        :items="snapshot.items"
        :choices="
          resource === 'extensions' ? { extensions: extensionSummary } : choices
        "
        :resource="resource"
        :details="details"
        :editable="editable"
        :disabled="saving || confirming"
        @edit="edit"
      />
      <div
        v-else
        class="max-h-96 divide-y divide-blue-100 overflow-auto rounded-xl border border-blue-100 dark:divide-blue-800 dark:border-blue-800"
      >
        <div
          v-for="row in snapshot.items"
          :key="row.id"
          class="flex items-start gap-3 p-3"
          :class="{
            'hover:bg-blue-50/50 dark:hover:bg-slate-800': numbers,
            'bg-blue-50/60 dark:bg-blue-950':
              numbers && selected.includes(row.id),
          }"
        >
          <input
            v-if="row.revision"
            v-model="selected"
            :value="row.id"
            :aria-label="row.name"
            :disabled="saving || confirming"
            type="checkbox"
            class="mt-1"
          />
          <span
            v-else
            class="i-lucide-file-check-2 mt-1 size-4 shrink-0 text-blue-600"
          />
          <div class="min-w-0 grow break-words">
            <div
              v-if="numbers"
              data-did
              class="flex flex-wrap items-center gap-x-5 gap-y-1.5"
            >
              <div class="w-full min-w-0 sm:w-48">
                <strong class="block text-base tabular-nums">
                  {{ row.name }}
                </strong>
                <span class="text-xs text-slate-500 dark:text-slate-300">
                  {{
                    t('JRC_CONTACT_CENTER.NUMBER_DESK.PABX_ID', {
                      id: row.id,
                    })
                  }}
                </span>
              </div>
              <span
                data-did-route
                class="flex min-w-0 grow basis-48 items-center gap-1.5 text-sm font-medium text-blue-800 dark:text-blue-200"
              >
                <span
                  aria-hidden="true"
                  class="size-4 shrink-0"
                  :class="
                    routeIcons[numberRoute(row)] || 'i-lucide-circle-help'
                  "
                />
                <span class="min-w-0">{{ details(row) }}</span>
              </span>
            </div>
            <template v-else>
              <strong>{{ row.name }}</strong>
              <span class="ml-1 text-xs text-slate-500">#{{ row.id }}</span>
              <p v-if="details(row)" class="mt-1">{{ details(row) }}</p>
            </template>
            <p v-if="row.saved_at" class="text-xs">
              {{ new Date(row.saved_at).toLocaleString('pt-BR') }}
            </p>
            <p
              v-if="row.status === 'changed'"
              class="mt-1 text-xs text-slate-600 dark:text-slate-300"
            >
              {{ label('CURRENT') }} · {{ row.local.name }}
              {{ details(row.local) }}
            </p>
            <p v-if="page && row.status !== 'same' && !row.revision">
              {{ label('NO_WRITE') }}
            </p>
          </div>
          <span
            v-if="page"
            class="rounded-lg px-2 py-1 text-xs font-semibold"
            :class="
              row.status === 'same'
                ? 'bg-emerald-50 text-emerald-800'
                : 'bg-blue-50 text-blue-800'
            "
            >{{ label(row.status) }}</span
          >
        </div>
        <p v-if="!snapshot.items.length" class="p-3">
          {{
            label(
              adding
                ? 'NO_NEW'
                : page
                  ? resource === 'hours'
                    ? 'NO_SHIFTS'
                    : 'EMPTY'
                  : 'LOCAL_EMPTY'
            )
          }}
        </p>
      </div>
      <div
        v-if="page && (page > 1 || snapshot.pages > 1)"
        class="flex items-center justify-between gap-2"
      >
        <button
          type="button"
          :disabled="busy || page <= 1 || !!items.length"
          class="text-blue-700 disabled:opacity-50 dark:text-blue-200"
          @click="load(page - 1)"
        >
          {{ label('PREVIOUS') }}
        </button>
        {{ label('PAGE', { page, pages: snapshot.pages }) }}
        <button
          type="button"
          :disabled="busy || page >= snapshot.pages || !!items.length"
          class="text-blue-700 disabled:opacity-50 dark:text-blue-200"
          @click="load(page + 1)"
        >
          {{ label('NEXT') }}
        </button>
      </div>
      <details v-if="snapshot.missing?.length">
        <summary class="cursor-pointer">
          {{ label('ABSENT', { count: snapshot.missing.length }) }}
        </summary>
        <p v-for="row in snapshot.missing" :key="row.id">
          {{ row.name }} #{{ row.id }}
        </p>
      </details>
      <div
        v-if="items.length && !editTarget"
        class="flex flex-wrap items-center justify-end gap-3 rounded-xl bg-blue-50 p-3 dark:bg-blue-950"
      >
        <template v-if="confirming">
          <p class="grow">
            {{ label('QUESTION', { count: items.length, unit: chosenUnit }) }}
          </p>
          <button type="button" :disabled="saving" @click="confirming = false">
            {{ label('CANCEL') }}
          </button>
          <button
            type="button"
            data-confirm
            :disabled="saving"
            class="rounded-lg bg-blue-700 px-3 py-2 font-semibold text-white"
            @click="save"
          >
            {{ label(saving ? 'SAVING' : 'CONFIRM') }}
          </button>
        </template>
        <button
          v-else
          type="button"
          data-sync
          class="rounded-lg bg-blue-700 px-3 py-2 font-semibold text-white"
          @click="confirming = true"
        >
          {{ label('IMPORT', { count: items.length }) }}
        </button>
      </div>
    </template>
    <dialog
      v-if="unified"
      ref="confirmEdit"
      aria-labelledby="import-to-edit"
      class="fixed inset-0 m-auto w-11/12 max-w-md space-y-5 rounded-2xl border border-blue-100 bg-white p-6 text-sm text-blue-950 shadow-xl backdrop:bg-blue-950/40 dark:bg-slate-900 dark:text-white"
      @cancel.prevent="!saving && cancelEdit()"
    >
      <template v-if="editTarget">
        <h3 id="import-to-edit" class="text-lg font-bold">
          {{ label('SAVE_EDIT') }}
        </h3>
        <p>
          {{
            label('IMPORT_FIRST', { name: editTarget.name, unit: chosenUnit })
          }}
        </p>
        <div class="flex flex-wrap justify-end gap-3">
          <button type="button" :disabled="saving" @click="cancelEdit">
            {{ label('CANCEL') }}
          </button>
          <button
            type="button"
            data-confirm-edit
            :disabled="saving"
            class="rounded-lg bg-blue-700 px-3 py-2 font-semibold text-white"
            @click="save"
          >
            {{ label(saving ? 'SAVING' : 'EDIT_REVIEW') }}
          </button>
        </div>
      </template>
    </dialog>
  </div>
</template>
