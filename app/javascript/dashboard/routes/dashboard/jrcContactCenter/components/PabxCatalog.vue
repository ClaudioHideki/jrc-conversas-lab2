<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { usePabxCatalogLabel } from './usePabxCatalogLabel';
import API from 'dashboard/api/jrcContactCenter';
import PabxQueueBatch from './PabxQueueBatch.vue';
import PabxResourceSync from './PabxResourceSync.vue';
import { catalogError } from './pabxCatalogState';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  canAdminister: { type: Boolean, required: true },
  fixedResource: { type: String, default: '' },
  unified: Boolean,
  canMonitor: Boolean,
  editable: Boolean,
  choices: { type: Object, default: () => ({}) },
  activeUnit: { type: Object, default: null },
});
const emit = defineEmits(['changed', 'saving', 'directories', 'edit', 'unit']);
const label = usePabxCatalogLabel();
const { t } = useI18n();
const strategies = computed(() => ({
  ringall: t('JRC_CONTACT_CENTER.PABX_PUBLICATION.V_ringall'),
  rrmemory: t('JRC_CONTACT_CENTER.PABX_PUBLICATION.V_rrmemory'),
  random: t('JRC_CONTACT_CENTER.PABX_PUBLICATION.V_random'),
  linear: t('JRC_CONTACT_CENTER.PABX_PUBLICATION.V_linear'),
}));
const queueInfo = ref(new Map());
const showQueueInfo = computed(
  () => props.unified && props.canAdminister && props.canMonitor
);
const categories = {
  queues: 'i-lucide-layers',
  extensions: 'i-lucide-phone',
  numbers: 'i-lucide-hash',
  ivr: 'i-lucide-workflow',
  audio: 'i-lucide-volume-2',
  hours: 'i-lucide-clock',
};
const category = ref(props.fixedResource || 'queues');
const embedded = computed(() => !!props.fixedResource);
const queues = computed(() => category.value === 'queues');
const pending = ref(false);
const saving = ref(false);
const message = ref('');
const snapshot = ref(null);
const query = ref('');
const limit = ref(10);
const selected = ref(null);
const batch = ref(false);
const editAfterLink = ref(false);
const imported = ref(0);
const unit = ref('');
const target = ref('');
const summary = computed(() => {
  const { items, missing } = snapshot.value;
  const linked = items.filter(item => item.local).length;
  return [
    ['ON_PABX', items.length, 'i-lucide-server'],
    ['LINKED', linked, 'i-lucide-link-2'],
    ['REVIEW', items.length - linked, 'i-lucide-unlink'],
    ['MISSING', missing.length, 'i-lucide-circle-alert'],
  ];
});
const matches = computed(() => {
  const text = query.value.trim().toLocaleLowerCase();
  return (snapshot.value?.items || []).filter(row =>
    [
      row.id,
      row.name,
      row.number,
      row.technical_name,
      row.local?.name,
      row.local?.unit,
    ].some(value =>
      String(value ?? '')
        .toLocaleLowerCase()
        .includes(text)
    )
  );
});
const unlinked = computed(() => matches.value.filter(row => !row.local));
const available = computed(() =>
  (snapshot.value?.available || []).filter(row => row.unit_id === unit.value)
);
const observation = computed(() =>
  new Date(snapshot.value.observed_at).toLocaleString('pt-BR')
);
let version = 0;
let controller;

function cancelLink() {
  batch.value = false;
  editAfterLink.value = false;
  selected.value = null;
  unit.value = '';
  target.value = '';
}
function onSaving(value) {
  saving.value = value;
  emit('saving', value);
}
function onSaved() {
  if (embedded.value) emit('changed');
}
function reset() {
  version += 1;
  controller?.abort();
  pending.value = false;
  saving.value = false;
  snapshot.value = null;
  queueInfo.value = new Map();
  message.value = '';
  imported.value = 0;
  query.value = '';
  limit.value = 10;
  cancelLink();
}
// The monitor is informational only. Never turn its agents into draft IDs.
async function readQueueInfo(request) {
  try {
    const { data } = await API.pabxMonitor(props.accountId, controller.signal);
    if (
      version !== request ||
      !showQueueInfo.value ||
      data.status !== 'ok' ||
      String(data.account_id) !== String(props.accountId) ||
      !Number.isFinite(Date.parse(data.observed_at)) ||
      !Array.isArray(data.queues)
    )
      return;
    const info = new Map();
    const byId = new Map();
    data.queues.forEach(item => {
      byId.set(item.id, byId.has(item.id) ? null : item);
    });
    snapshot.value.items.forEach(row => {
      if (!row.number || !row.technical_name) return;
      const observed = byId.get(row.id);
      if (
        !observed ||
        observed.number !== row.number ||
        observed.name !== row.technical_name
      )
        return;
      info.set(row.id, {
        strategy: Object.hasOwn(strategies.value, observed.strategy)
          ? strategies.value[observed.strategy]
          : '—',
        members: Array.isArray(observed.members)
          ? observed.members.length
          : '—',
      });
    });
    queueInfo.value = info;
  } catch {
    // A missing monitor must not turn a successful catalog read into a failure.
  }
}
async function consult(count = 0) {
  if (saving.value || pending.value) return;
  reset();
  imported.value = count;
  const request = version;
  pending.value = true;
  controller = new AbortController();
  try {
    const { data } = await API.pabxCatalog(
      props.accountId,
      category.value,
      controller.signal
    );
    if (version !== request) return;
    message.value = catalogError(data, props.accountId, {
      remote: true,
      queues: true,
    });
    if (!message.value) {
      snapshot.value = data;
      if (showQueueInfo.value && data.items.length) readQueueInfo(request);
    }
  } catch (error) {
    if (version === request) {
      message.value = [401, 403, 404].includes(error.response?.status)
        ? 'DENIED'
        : 'UNAVAILABLE';
    }
  } finally {
    if (version === request) pending.value = false;
  }
}

function selectCategory(name) {
  if (embedded.value || saving.value || name === category.value) return;
  reset();
  category.value = name;
  if (queues.value) consult();
}
watch(
  () => [props.accountId, props.canAdminister, props.fixedResource],
  () => {
    reset();
    category.value = props.fixedResource || 'queues';
    // A delegated user opens the general hub in manual preview mode.
    if (queues.value && (embedded.value || props.canAdminister)) consult();
  },
  { immediate: true }
);
watch(query, () => {
  limit.value = 10;
});
onBeforeUnmount(reset);

function review(row, edit = false) {
  cancelLink();
  editAfterLink.value = edit;
  if (props.unified && snapshot.value.units.length === 1)
    unit.value = snapshot.value.units[0].id;
  selected.value = row;
}
async function persist(payload) {
  if (saving.value) return;
  const request = version;
  onSaving(true);
  let result = 'UNCERTAIN';
  try {
    const { data } = await API.importPabxQueue(props.accountId, payload);
    if (
      String(data.account_id) === String(props.accountId) &&
      data.state === 'saved' &&
      data.provider_applied === false &&
      (!payload.items ||
        (data.count === payload.items.length &&
          data.unit_id === payload.unit_id))
    )
      result = 'SAVED';
  } catch (error) {
    const status = error.response?.status;
    if ([401, 403, 404].includes(status)) result = 'DENIED';
    if ([409, 428].includes(status)) result = 'STALE';
  }
  if (version !== request) return;
  onSaving(false);
  if (result === 'SAVED' && payload.items) {
    const refresh = consult(payload.items.length);
    emit('changed');
    await refresh;
    return;
  }
  if (result === 'SAVED' && props.unified) {
    const openEditor = editAfterLink.value;
    const refresh = consult();
    const current = version;
    emit('changed');
    await refresh;
    if (version !== current || !snapshot.value) return;
    const row = snapshot.value.items.find(
      item => item.id === payload.remote_id
    );
    if (
      openEditor &&
      props.editable &&
      row?.local?.unit_id === payload.unit_id &&
      (!payload.queue_id || row.local.id === payload.queue_id)
    ) {
      emit('edit', { row, unitId: payload.unit_id });
    } else message.value = openEditor ? 'UNMATCHED' : result;
    return;
  }
  reset();
  message.value = result;
  if (result === 'SAVED') emit('changed');
}
async function save() {
  if (saving.value || !selected.value || !target.value || !unit.value) return;
  const local = available.value.find(row => row.id === target.value);
  if (!local && target.value !== 'new') return;
  await persist({
    mode: local ? 'link' : 'create',
    remote_id: selected.value.id,
    revision: selected.value.revision,
    unit_id: unit.value,
    ...(local ? { queue_id: local.id, local_revision: local.revision } : {}),
  });
}
</script>

<template>
  <section
    data-pabx-catalog
    :data-sync-resource="fixedResource || undefined"
    :class="
      activeUnit
        ? 'flex flex-wrap items-center justify-between gap-4'
        : 'space-y-4'
    "
    class="rounded-2xl border border-blue-200 bg-white p-4 text-sm text-[#102252] shadow-sm sm:p-5 dark:border-blue-800 dark:bg-[#101d38] dark:text-blue-50"
  >
    <div class="flex flex-wrap items-center justify-between gap-3">
      <div class="flex items-center gap-3">
        <span
          class="flex size-11 shrink-0 items-center justify-center rounded-xl bg-blue-50 text-blue-700 dark:bg-blue-950 dark:text-blue-300"
        >
          <span
            class="size-6"
            :class="embedded ? categories[category] : 'i-lucide-refresh-cw'"
          />
        </span>
        <div>
          <h3 class="flex flex-wrap items-center gap-2 text-lg font-bold">
            {{
              label(
                unified ? 'REMOTE' : embedded ? 'SYNC.' + category : 'TITLE'
              )
            }}
            <span
              v-if="!unified"
              class="rounded-full bg-blue-50 px-2 py-1 text-xs font-semibold text-blue-800 dark:bg-blue-900 dark:text-blue-100"
              >{{ label('SOURCE') }}</span
            >
          </h3>
          <p v-if="!unified" class="text-slate-600 dark:text-slate-300">
            {{
              label(embedded ? 'SYNC_DESCRIPTION.' + category : 'DESCRIPTION')
            }}
          </p>
        </div>
      </div>
      <button
        v-if="queues"
        type="button"
        data-consult
        :disabled="saving || pending"
        class="inline-flex items-center gap-2 rounded-xl bg-blue-700 px-4 py-2.5 font-semibold text-white hover:bg-blue-800 disabled:opacity-60"
        @click="consult()"
      >
        <span class="i-lucide-cloud-download size-5" />
        {{ label(pending ? 'LOADING' : snapshot ? 'REFRESH' : 'CONSULT') }}
      </button>
    </div>
    <div
      v-if="!embedded"
      class="flex flex-wrap gap-2"
      role="group"
      :aria-label="label('CATEGORIES')"
    >
      <button
        v-for="(icon, name) in categories"
        :key="name"
        type="button"
        :data-resource="name"
        :aria-pressed="category === name"
        :disabled="saving || (!canAdminister && name !== 'queues')"
        class="inline-flex items-center gap-2 rounded-lg border px-3 py-2 font-semibold disabled:opacity-50"
        :class="
          category === name
            ? 'border-blue-700 bg-blue-700 text-white'
            : 'border-blue-100 bg-blue-50 text-blue-900 hover:border-blue-400 dark:border-blue-800 dark:bg-blue-950 dark:text-blue-100'
        "
        @click="selectCategory(name)"
      >
        <span class="size-4" :class="icon" />{{ label(name) }}
      </button>
    </div>
    <PabxResourceSync
      v-if="!queues && canAdminister"
      :key="category"
      :account-id="accountId"
      :resource="category"
      auto-consult
      :embedded="embedded"
      :unified="unified"
      :editable="editable"
      :choices="choices"
      :active-unit="activeUnit"
      @unit="emit('unit', $event)"
      @edit="emit('edit', $event)"
      @saving="onSaving"
      @saved="onSaved"
      @directories="emit('directories', $event)"
    />
    <p
      v-if="!canAdminister && !embedded"
      class="text-sm text-slate-600 dark:text-slate-300"
    >
      {{ label('LIMITED') }}
    </p>
    <p
      v-if="message"
      :role="message === 'SAVED' ? 'status' : 'alert'"
      class="rounded-lg p-3"
      :class="
        message === 'SAVED'
          ? 'bg-emerald-50 text-emerald-900 dark:bg-emerald-950 dark:text-emerald-100'
          : 'bg-amber-50 text-amber-900 dark:bg-amber-950 dark:text-amber-100'
      "
    >
      {{ label(message) }}
    </p>
    <p
      v-if="imported"
      role="status"
      class="rounded-lg bg-emerald-50 p-3 text-emerald-900"
    >
      {{ label('BATCH_DONE', { count: imported }) }}
    </p>
    <template v-if="snapshot">
      <div v-if="queues" class="grid grid-cols-2 gap-2 lg:grid-cols-4">
        <div
          v-for="[name, count, icon] in summary"
          :key="name"
          class="flex items-center gap-3 rounded-xl border border-blue-100 bg-slate-50 p-3 dark:border-blue-800 dark:bg-[#16294b]"
        >
          <span
            class="size-5 shrink-0"
            :class="[
              icon,
              name === 'REVIEW' && count
                ? 'text-amber-600'
                : 'text-blue-600 dark:text-blue-300',
            ]"
          />
          <div>
            <div class="text-xl font-bold leading-tight">{{ count }}</div>
            <div class="text-xs font-semibold">{{ label(name) }}</div>
          </div>
        </div>
      </div>
      <div class="flex flex-wrap items-center justify-between gap-2">
        <input
          v-model="query"
          type="search"
          class="m-0 w-full rounded-lg border border-blue-200 bg-transparent px-3 py-2 text-sm sm:max-w-xs dark:border-blue-800"
          :placeholder="label('FILTER')"
          :aria-label="label('FILTER')"
          :disabled="saving"
          @input="cancelLink"
        />
        <button
          v-if="queues && !batch && unlinked.length && snapshot.units.length"
          data-batch-open
          type="button"
          :disabled="saving"
          class="inline-flex items-center gap-2 rounded-lg bg-blue-700 px-4 py-2 font-semibold text-white"
          @click="
            cancelLink();
            batch = true;
          "
        >
          <span class="i-lucide-list-checks size-4" />{{ label('BATCH_OPEN') }}
        </button>
        <span
          data-pabx-connected
          role="status"
          class="text-xs font-semibold text-emerald-700 dark:text-emerald-300"
        >
          {{ label('READ_OK', { time: observation }) }}
        </span>
      </div>
      <PabxQueueBatch
        v-if="batch"
        :rows="unlinked"
        :units="snapshot.units"
        :available="snapshot.available"
        :saving="saving"
        @cancel="cancelLink"
        @save="persist"
      />
      <div
        v-else
        class="divide-y divide-blue-100 overflow-hidden rounded-xl border border-blue-100 dark:divide-blue-800 dark:border-blue-800"
      >
        <div
          class="hidden items-center gap-3 bg-blue-50 p-3 text-xs font-semibold md:grid dark:bg-blue-950"
          :class="queues ? 'grid-cols-4' : 'grid-cols-1'"
        >
          <span>{{ label('EXTERNAL') }}</span>
          <template v-if="queues">
            <template v-if="showQueueInfo">
              <span>{{ label('STRATEGY') }}</span>
              <span>{{ label('MEMBER_COUNT') }}</span>
            </template>
            <template v-else>
              <span>{{ label('LOCAL') }}</span>
              <span>{{ label('UNIT') }}</span>
            </template>
            <span>{{ label('STATUS') }}</span>
          </template>
        </div>
        <div
          v-for="row in matches.slice(0, limit)"
          :key="row.id"
          :data-remote-id="row.id"
        >
          <div
            class="grid items-center gap-2 break-words p-3 md:gap-3"
            :class="queues ? 'md:grid-cols-4' : 'md:grid-cols-1'"
          >
            <div
              class="flex min-w-0 flex-wrap items-center gap-2 font-semibold"
            >
              <span>{{ row.name }}</span
              ><span
                class="rounded bg-slate-100 px-1.5 text-xs font-normal text-slate-600 dark:bg-slate-800 dark:text-slate-200"
                >#{{ row.id }}</span
              >
              <span
                v-if="
                  row.number ||
                  (row.technical_name && row.name !== row.technical_name)
                "
                class="w-full text-xs font-normal text-slate-600 dark:text-slate-300"
              >
                {{
                  [
                    row.number && label('QUEUE_NUMBER', { number: row.number }),
                    row.technical_name &&
                      row.name !== row.technical_name &&
                      label('QUEUE_TECH', { name: row.technical_name }),
                  ]
                    .filter(Boolean)
                    .join(' · ')
                }}
              </span>
            </div>
            <template v-if="queues">
              <template v-if="showQueueInfo">
                <div>
                  <span class="md:hidden">{{ label('STRATEGY') }}</span>
                  {{ queueInfo.get(row.id)?.strategy ?? '—' }}
                </div>
                <div>
                  <span class="md:hidden">{{ label('MEMBER_COUNT') }}</span>
                  {{ queueInfo.get(row.id)?.members ?? '—' }}
                </div>
              </template>
              <template v-else>
                <div v-if="row.local">
                  <span class="md:hidden">{{ label('LOCAL') }} · </span
                  >{{ row.local.name }}
                </div>
                <span v-else class="hidden md:block">—</span>
                <div v-if="row.local">
                  <span class="md:hidden">{{ label('UNIT') }} · </span
                  >{{ row.local.unit }}
                </div>
                <span v-else class="hidden md:block">—</span>
              </template>
              <div v-if="row.local" class="flex flex-wrap items-center gap-2">
                <span
                  v-if="showQueueInfo"
                  class="w-full text-xs text-slate-600 dark:text-slate-300"
                  >{{ [row.local.name, row.local.unit].join(' · ') }}</span
                >
                <span
                  class="inline-flex items-center gap-1 rounded-full bg-emerald-50 px-2 py-1 text-xs font-semibold text-emerald-800 dark:bg-emerald-950 dark:text-emerald-200"
                  ><span class="i-lucide-check size-4" />{{
                    label('LINKED_ROW')
                  }}</span
                >
                <button
                  v-if="unified && editable"
                  type="button"
                  data-remote-edit
                  :disabled="saving"
                  :aria-label="label('EDIT_LABEL', { name: row.name })"
                  class="inline-flex items-center gap-1 rounded-lg px-2 py-1.5 font-semibold text-blue-700 hover:bg-blue-100 dark:text-blue-200 dark:hover:bg-blue-900"
                  @click="emit('edit', { row, unitId: row.local.unit_id })"
                >
                  <span class="i-lucide-pencil size-4" />{{ label('EDIT_ROW') }}
                </button>
                <span v-if="row.local.status === 'inactive'" class="text-xs">{{
                  label('INACTIVE')
                }}</span>
                <span v-if="row.local.name !== row.name" class="text-xs">{{
                  label('OTHER_NAME')
                }}</span>
              </div>
              <div v-else>
                <button
                  type="button"
                  data-link
                  :disabled="saving || !snapshot.units.length"
                  class="inline-flex items-center gap-1 rounded-lg border border-blue-200 px-3 py-1.5 font-semibold text-blue-700 hover:bg-blue-50 disabled:opacity-50 dark:border-blue-700 dark:text-blue-200 dark:hover:bg-blue-900"
                  @click="review(row)"
                >
                  <span class="i-lucide-link-2 size-4" />{{ label('LINK') }}
                </button>
                <button
                  v-if="unified && editable"
                  type="button"
                  data-link-edit
                  :disabled="saving || !snapshot.units.length"
                  class="inline-flex items-center gap-1 rounded-lg px-2 py-1.5 font-semibold text-blue-700 hover:bg-blue-100 dark:text-blue-200 dark:hover:bg-blue-900"
                  @click="review(row, true)"
                >
                  <span class="i-lucide-pencil size-4" />{{
                    label('LINK_EDIT')
                  }}
                </button>
              </div>
            </template>
          </div>
          <form
            v-if="selected?.id === row.id"
            class="space-y-3 bg-blue-50 p-4 dark:bg-blue-950"
            @submit.prevent="save"
          >
            <div class="grid gap-3 md:grid-cols-2">
              <label class="min-w-0 font-semibold"
                >{{ label('UNIT') }}
                <select
                  v-model="unit"
                  data-unit
                  required
                  :disabled="saving"
                  class="mb-0 mt-1 w-full rounded-lg border border-blue-200 bg-white p-2 text-sm font-normal dark:border-blue-700 dark:bg-slate-900"
                  @change="target = ''"
                >
                  <option disabled value="">{{ label('CHOOSE') }}</option>
                  <option
                    v-for="item in snapshot.units"
                    :key="item.id"
                    :value="item.id"
                  >
                    {{ item.name }}
                  </option>
                </select>
              </label>
              <label class="min-w-0 font-semibold"
                >{{ label('DESTINATION') }}
                <select
                  v-model="target"
                  data-target
                  required
                  :disabled="!unit || saving"
                  class="mb-0 mt-1 w-full rounded-lg border border-blue-200 bg-white p-2 text-sm font-normal dark:border-blue-700 dark:bg-slate-900"
                >
                  <option disabled value="">{{ label('CHOOSE_QUEUE') }}</option>
                  <option
                    v-for="item in available"
                    :key="item.id"
                    :value="item.id"
                  >
                    {{ item.name }}
                  </option>
                  <option value="new">{{ label('CREATE') }}</option>
                </select>
              </label>
            </div>
            <p v-if="target">
              {{ label(target === 'new' ? 'CREATE_NOTE' : 'MATCH_NOTE') }}
            </p>
            <div class="flex flex-wrap justify-end gap-2">
              <button
                type="button"
                class="rounded-lg px-3 py-2"
                :disabled="saving"
                @click="cancelLink"
              >
                {{ label('CANCEL') }}
              </button>
              <button
                type="submit"
                class="rounded-lg bg-blue-700 px-4 py-2 font-semibold text-white disabled:opacity-50"
                :disabled="saving || !unit || !target"
              >
                {{ label(saving ? 'SAVING' : 'SAVE') }}
              </button>
            </div>
          </form>
        </div>
        <p v-if="!matches.length" class="p-4">{{ label('EMPTY') }}</p>
      </div>
      <button
        v-if="!batch && limit < matches.length"
        type="button"
        class="font-semibold text-blue-700 dark:text-blue-200"
        @click="limit += 10"
      >
        {{ label('MORE') }}
      </button>
      <p v-if="queues && !snapshot.units.length" role="status">
        {{ label('NO_UNIT') }}
      </p>
      <details v-if="queues && snapshot.missing.length">
        <summary class="cursor-pointer">{{ label('MISSING_NOTE') }}</summary>
        <ul>
          <li v-for="item in snapshot.missing" :key="item.id">
            {{ item.name }} · {{ item.unit }}
          </li>
        </ul>
      </details>
    </template>
    <div
      class="flex w-full flex-wrap items-center justify-between gap-2 text-xs text-slate-600 dark:text-slate-300"
    >
      <span class="inline-flex items-center gap-2"
        ><span
          class="i-lucide-shield-check size-4 shrink-0 text-blue-700 dark:text-blue-300"
        />{{
          label(unified ? 'DISPLAY_NOTE' : queues ? 'LOCAL_NOTE' : 'SYNC_NOTE')
        }}</span
      >
      <button
        v-if="snapshot && !unified"
        type="button"
        class="font-semibold text-blue-700 dark:text-blue-200"
        :disabled="saving"
        @click="reset"
      >
        {{ label('CLOSE') }}
      </button>
    </div>
  </section>
</template>
