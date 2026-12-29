<script setup>
import { computed, onBeforeUnmount, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import { catalogError } from './pabxCatalogState';
import PabxPublicationFields from './PabxPublicationFields.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  resource: { type: String, required: true },
  routingReadOnly: Boolean,
  queueMode: { type: String, default: '' },
  queueTarget: { type: Object, default: null },
});
const emit = defineEmits(['removed', 'closed']);
const { t } = useI18n();
const label = (key, args = {}) =>
  t(`JRC_CONTACT_CENTER.PABX_PUBLICATION.${key}`, args);
const open = ref(false);
const unit = ref('');
const units = ref([]);
const busy = ref('');
const message = ref('');
const catalogIssue = ref('');
const options = ref(null);
const review = ref(null);
const draft = ref({});
const receipt = ref(null);
const confirmed = ref(false);
const chosen = computed(() => units.value.find(row => row.id === unit.value));
const queueSources = computed(() => {
  const rows = options.value?.choices.queues || [];
  const row = props.queueTarget;
  if (props.queueMode === 'new')
    return rows.filter(
      item =>
        !item.external_id &&
        (!row ||
          (item.id === row.local?.id && row.local?.unit_id === unit.value))
    );
  if (props.queueMode !== 'edit') return rows;
  const matches = rows.filter(
    item => String(item.external_id) === String(row?.id)
  );
  return matches.length === 1 &&
    matches[0].id === row?.local?.id &&
    unit.value === row?.local?.unit_id
    ? matches
    : [];
});
const button =
  'inline-flex items-center justify-center gap-2 rounded-lg bg-blue-700 px-4 py-2 text-sm font-semibold text-white hover:bg-blue-800 disabled:opacity-50';
let version = 0;
let controller;
function reset() {
  version += 1;
  controller?.abort();
  busy.value = '';
  message.value = '';
  catalogIssue.value = '';
  review.value = null;
  receipt.value = null;
  confirmed.value = false;
  options.value = null;
  draft.value = {};
}
function close() {
  const refresh = !!receipt.value;
  reset();
  units.value = [];
  unit.value = '';
  open.value = false;
  emit('closed', refresh);
}
watch(() => [props.accountId, props.resource], close, { flush: 'sync' });
onBeforeUnmount(reset);
function valid(data) {
  return (
    String(data.account_id) === String(props.accountId) &&
    (!unit.value || data.unit_id === unit.value)
  );
}
function errorMessage(error, action) {
  const status = error?.response?.status;
  if ([401, 403, 404].includes(status)) return 'DENIED';
  if ([409, 428].includes(status)) return 'STALE';
  if ([400, 422].includes(status)) return 'INVALID';
  return action === 'publish' ? 'UNKNOWN' : 'UNAVAILABLE';
}
// A unit may have a synchronized catalog without an enabled write scope.
// Read only the existing local snapshot, through its own authorization checks.
async function loadRoutingSnapshot(request, params) {
  const { data } = await API.pabxEntries(
    props.accountId,
    props.resource,
    params,
    controller.signal
  );
  if (request !== version) return;
  catalogIssue.value = catalogError(data, props.accountId, {
    unitId: unit.value,
  });
  if (catalogIssue.value) return;
  units.value = data.units;
  message.value = 'READ_ONLY';
  if (!unit.value) return;
  const rows = data.items.map(row => ({ ...row, external_id: row.id }));
  options.value = {
    readOnly: true,
    choices: {
      [props.resource]: rows,
      audio:
        data.routing
          ?.filter(row => row.resource === 'audio')
          .map(row => ({ ...row, external_id: row.id })) || [],
    },
  };
}
async function load() {
  reset();
  open.value = true;
  busy.value = 'loading';
  const request = version;
  controller = new AbortController();
  try {
    const params = unit.value ? { unit_id: unit.value } : {};
    const routing = ['ivr', 'numbers'].includes(props.resource);
    if (routing && props.routingReadOnly) {
      await loadRoutingSnapshot(request, params);
      return;
    }
    const { data } = await API.publicationOptions(
      props.accountId,
      props.resource,
      params,
      controller.signal
    );
    if (request !== version) return;
    if (
      routing &&
      data.state === 'disabled' &&
      String(data.account_id) === String(props.accountId)
    ) {
      await loadRoutingSnapshot(request, params);
      return;
    }
    if (data.state === 'disabled') message.value = 'DISABLED';
    else if (!valid(data) || data.state !== 'ready') message.value = 'DENIED';
    else {
      units.value = data.units;
      if (props.queueMode === 'new' && !unit.value && data.units.length === 1) {
        unit.value = data.units[0].id;
        await load();
        return;
      }
      if (unit.value) options.value = data;
    }
  } catch (error) {
    if (request === version) message.value = errorMessage(error, 'load');
  } finally {
    if (request === version) busy.value = '';
  }
}
function edit() {
  review.value = null;
  confirmed.value = false;
}
async function submit(action, row = null) {
  if (busy.value || !options.value || options.value.readOnly || !unit.value)
    return;
  const request = version;
  const body = { unit_id: unit.value };
  if (action === 'check') body.publication_id = row.id;
  else if (action === 'review')
    body.draft = JSON.parse(JSON.stringify(draft.value));
  else {
    if (!confirmed.value || !review.value) return;
    const { revision, expires, fields } = review.value;
    Object.assign(body, { confirm: true, revision, expires, draft: fields });
  }
  message.value = '';
  busy.value = action;
  try {
    const { data } = await API.pabxPublication(
      props.accountId,
      props.resource,
      action,
      body
    );
    if (request !== version) return;
    if (!valid(data)) {
      reset();
      message.value = 'DENIED';
    } else if (
      action === 'review' &&
      data.state === 'review' &&
      data.revision
    ) {
      review.value = { ...data, fields: body.draft };
    } else if (
      ['confirmed', 'uncertain', 'accepted', 'rejected', 'sending'].includes(
        data.state
      )
    ) {
      reset();
      receipt.value = data;
      if (
        props.resource === 'extensions' &&
        data.operation === 'delete' &&
        data.state === 'confirmed'
      )
        emit('removed');
    } else {
      reset();
      message.value = 'UNKNOWN';
    }
  } catch (error) {
    if (request !== version) return;
    const result = errorMessage(error, action);
    if (result !== 'INVALID' || action !== 'review') reset();
    message.value = result;
  } finally {
    if (request === version) busy.value = '';
  }
}
// Both custom editors use the same signed review and reconciliation lifecycle.
const extensionFlow = reactive({
  unit,
  units,
  options,
  catalogIssue,
  message,
  busy,
  draft,
  review,
  receipt,
  confirmed,
  load,
  submit,
  close,
  edit,
});
function openUnit(id) {
  unit.value = id || '';
  return load();
}
function dismiss() {
  if (busy.value !== 'publish') close();
}
defineExpose({ load, openUnit, dismiss });
</script>

<template>
  <template v-if="resource === 'extensions' && $slots.extensions">
    <slot v-if="open" name="extensions" :flow="extensionFlow" />
  </template>
  <slot
    v-else-if="['numbers', 'ivr'].includes(resource) && $slots.routing"
    name="routing"
    :flow="extensionFlow"
  />
  <div v-else class="space-y-3 text-sm" data-brd-publication>
    <button
      v-if="!open"
      type="button"
      :class="button"
      data-publish-open
      @click="load"
    >
      <span class="i-lucide-cloud-upload size-4" />{{ label('OPEN') }}
    </button>
    <section
      v-else
      class="space-y-4 rounded-xl border border-blue-200 bg-white p-4 dark:border-blue-800 dark:bg-slate-950"
    >
      <div class="flex flex-wrap items-center justify-between gap-3">
        <h3 class="flex items-center gap-2 font-bold">
          <span class="i-lucide-cloud-upload size-5 text-blue-600" />{{
            label('OPEN')
          }}
          <span
            class="rounded-full bg-blue-50 px-2 py-1 text-xs text-blue-800"
            >{{ label('DIRECTION') }}</span
          >
        </h3>
        <button type="button" :disabled="busy === 'publish'" @click="close">
          {{ label('CLOSE') }}
        </button>
      </div>
      <p>{{ label('INTRO') }}</p>
      <label v-if="units.length" class="block font-semibold">
        {{ label('UNIT') }}
        <select
          v-model="unit"
          data-publish-unit
          :disabled="!!busy || !!review || !!queueTarget"
          class="mb-0 mt-1 w-full rounded-lg border border-blue-200 bg-transparent p-2 text-sm dark:border-blue-700 dark:bg-slate-900"
          @change="load"
        >
          <option disabled value="">{{ label('CHOOSE') }}</option>
          <option v-for="item in units" :key="item.id" :value="item.id">
            {{ item.name }}
          </option>
        </select>
      </label>
      <div
        v-if="receipt"
        role="status"
        class="rounded-lg p-3"
        :class="
          receipt.state === 'confirmed'
            ? 'bg-emerald-50 text-emerald-900'
            : 'bg-amber-50 text-amber-900'
        "
      >
        <strong>{{ label(receipt.state) }} · #{{ receipt.id }}</strong>
        <p>
          {{ label(receipt.state === 'confirmed' ? 'CHECKED' : 'CHECK_NOTE') }}
        </p>
      </div>
      <button
        v-if="(receipt || message) && !options && !busy"
        type="button"
        class="font-semibold text-blue-700 dark:text-blue-300"
        @click="load"
      >
        {{ label('RELOAD') }}
      </button>
      <template v-if="options">
        <slot
          v-if="queueMode === 'new' && !queueTarget && !busy && !review"
          name="register"
          :unit="unit"
        />
        <details
          v-if="options.history.length"
          class="rounded-lg bg-slate-50 p-3 dark:bg-slate-900"
        >
          <summary class="cursor-pointer font-semibold">
            {{ label('HISTORY') }}
          </summary>
          <div
            v-for="row in options.history"
            :key="row.id"
            class="mt-2 flex flex-wrap items-center gap-3"
          >
            <span
              >#{{ row.id }} · {{ new Date(row.at).toLocaleString('pt-BR') }} ·
              {{ label(row.operation) }} · {{ label(row.state) }}</span
            >
            <button
              v-if="['uncertain', 'sending', 'accepted'].includes(row.state)"
              :disabled="!!busy || !!review"
              type="button"
              class="font-semibold text-blue-700 dark:text-blue-300"
              data-reconcile
              @click="submit('check', row)"
            >
              {{ label('CHECK') }}
            </button>
          </div>
        </details>
        <p
          v-if="queueTarget && queueSources.length !== 1"
          role="alert"
          class="rounded-lg bg-amber-50 p-3 text-amber-900"
        >
          {{ t('JRC_CONTACT_CENTER.PABX_CATALOG.UNMATCHED') }}
        </p>
        <form
          v-else-if="!queueMode || queueSources.length"
          class="space-y-3"
          @submit.prevent="submit('review')"
        >
          <p v-if="queueTarget" class="font-semibold">
            {{
              t('JRC_CONTACT_CENTER.PABX_CATALOG.QUEUE_SOURCE', {
                name: queueSources[0].name,
              })
            }}
          </p>
          <fieldset :disabled="!!busy || !!review" class="min-w-0">
            <PabxPublicationFields
              :key="unit"
              v-model="draft"
              :choices="options.choices"
              :source-options="queueMode ? queueSources : null"
              :initial-source="queueTarget ? queueSources[0].id : ''"
              :initial-number="queueTarget?.number"
              :lock-source="!!queueTarget"
              :resource="resource"
            />
          </fieldset>
          <button
            v-if="!review"
            type="submit"
            :disabled="!!busy || (!!queueMode && !draft.members?.length)"
            :class="button"
            data-review-write
          >
            {{ label('REVIEW') }}
          </button>
        </form>
        <p v-else>{{ label('EMPTY_QUEUE') }}</p>
        <div
          v-if="review"
          class="space-y-3 rounded-xl border border-amber-300 bg-amber-50 p-4 text-amber-950"
          data-publish-review
        >
          <strong
            >{{ label(review.operation) }} · {{ chosen?.name }} ·
            {{ t('JRC_CONTACT_CENTER.PABX_CATALOG.' + resource) }}</strong
          >
          <p>{{ label('IMPACT') }}</p>
          <label class="flex items-start gap-2">
            <input
              v-model="confirmed"
              data-publish-consent
              type="checkbox"
              :disabled="!!busy"
              class="mt-1"
            />
            {{ label('CONSENT') }}
          </label>
          <div class="flex flex-wrap justify-end gap-3">
            <button type="button" :disabled="!!busy" @click="edit">
              {{ label('EDIT') }}
            </button>
            <button
              type="button"
              data-send
              :class="button"
              :disabled="!!busy || !confirmed"
              @click="submit('publish')"
            >
              {{ label('OPEN') }}
            </button>
          </div>
        </div>
      </template>
      <p v-if="busy" role="status">
        {{ label(busy === 'publish' ? 'SENDING' : 'READING') }}
      </p>
      <p
        v-if="message"
        class="rounded-lg bg-amber-50 p-3 text-amber-900"
        role="alert"
      >
        {{ label(message) }}
      </p>
    </section>
  </div>
</template>
