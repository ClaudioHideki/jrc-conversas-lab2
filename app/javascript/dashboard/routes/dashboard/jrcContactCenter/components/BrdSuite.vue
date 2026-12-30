<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import OperatorActions from './OperatorActions.vue';
import BrdResults from './BrdResults.vue';
import { inputType, resources, serialize, visibleInput } from './brdFields';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  resource: { type: String, required: true },
  operatorUnit: { type: [String, Number], default: '' },
  operatorSession: { type: String, default: '' },
});
const emit = defineEmits(['sessionExpired']);
const { t, tm, rt, te } = useI18n();
const messages = computed(() => tm('JRC_CONTACT_CENTER.BRD_SUITE'));
const tr = key => {
  const value = key
    .split('.')
    .reduce((obj, part) => obj?.[part], messages.value);
  return value ? rt(value) : key;
};
const fieldName = key =>
  te('JRC_CONTACT_CENTER.BRD_SUITE.FIELDS.' + key)
    ? tr('FIELDS.' + key)
    : key.charAt(0).toUpperCase() + key.slice(1).replaceAll('_', ' ');
const optionName = (key, value) => {
  if (key === 'xls') return tr('OPTIONS.xls');
  return te('JRC_CONTACT_CENTER.BRD_SUITE.OPTIONS.' + value)
    ? tr('OPTIONS.' + value)
    : value;
};
const open = ref(false);
const busy = ref(false);
const units = ref([]);
const unit = ref('');
const area = ref('');
const actions = ref([]);
const receipts = ref([]);
const operation = ref('');
const history = computed(() =>
  receipts.value.filter(item => item.operation === operation.value)
);
const input = ref({});
const result = ref(null);
const message = ref('');
const review = ref(null);
const loadingFile = ref(false);
const speechReference = ref('');
const operator = computed(() => props.resource === 'operator');
const desk = key => rt(tm('JRC_CONTACT_CENTER.OPERATOR_DESK')[key]);
const didLabels = {
  alias: 'DID_ALIAS',
  obs: 'DID_DESC',
  id: 'DID_ID',
};
const importStatus = ref(null);
const isDid = computed(() =>
  ['A054', 'A055', 'A056', 'A057'].includes(operation.value)
);
const fixed = key =>
  isDid.value &&
  (key === 'accountcode' || (operation.value === 'A054' && key === 'id'));
const code = ref('');
let request;
let generation = 0;
const available = computed(() =>
  actions.value.filter(item => Boolean(item.operator) === operator.value)
);
const areas = computed(() =>
  [...new Set(available.value.map(item => item.area))].sort()
);
const options = computed(() =>
  available.value.filter(item => item.area === area.value)
);
const action = computed(() =>
  options.value.find(item => item.id === operation.value)
);
const writing = computed(() => action.value?.mode === 'write');
const fields = computed(() =>
  Object.entries(action.value?.fields || {}).filter(([key]) =>
    visibleInput(key, input.value, action.value.fields)
  )
);
const choices = (key, kind) => {
  if (kind === 'identifier') return action.value.targets;
  if (kind === 'boolean')
    return action.value.choices?.[key] || ['true', 'false'];
  return action.value.choices?.[key];
};
function reset() {
  generation += 1;
  request?.abort();
  importStatus.value = null;
  busy.value = false;
  loadingFile.value = false;
  code.value = '';
  input.value = {};
  result.value = null;
  review.value = null;
  message.value = '';
}
function chooseOperator(item) {
  reset();
  area.value = item?.area || '';
  operation.value = item?.id || '';
}
function close() {
  reset();
  speechReference.value = '';
  open.value = false;
  units.value = [];
  receipts.value = [];
  unit.value = '';
  actions.value = [];
  area.value = '';
  operation.value = '';
}
onBeforeUnmount(close);
watch(
  area,
  () => {
    operation.value = '';
    reset();
  },
  { flush: 'sync' }
);
watch(operation, reset, { flush: 'sync' });
watch(
  input,
  () => {
    importStatus.value = null;
    review.value = null;
    result.value = null;
    message.value = '';
  },
  { deep: true, flush: 'sync' }
);
async function perform(task, receive, sending = false) {
  generation += 1;
  const current = generation;
  request = new AbortController();
  busy.value = true;
  message.value = '';
  try {
    const { data } = await task(request.signal);
    if (current !== generation) return;
    if (
      data.contract_version !== 1 ||
      data.account_id !== String(props.accountId)
    )
      throw new Error('scope');
    receive(data);
  } catch (error) {
    if (current !== generation) return;
    review.value = null;
    if (['C011', 'A005'].includes(operation.value)) input.value = {};
    const status = error.response?.status;
    if (
      props.operatorSession &&
      (error.response?.data?.error === 'OPERATOR_SESSION_EXPIRED' ||
        [401, 403, 404].includes(status) ||
        ['scope', 'unit'].includes(error.message))
    ) {
      emit('sessionExpired');
      return;
    }
    if (
      operator.value &&
      ([401, 403, 404].includes(status) ||
        error.message === 'scope' ||
        error.message === 'unit')
    ) {
      chooseOperator(null);
      actions.value = [];
      receipts.value = [];
    }
    const known = {
      401: 'DENIED',
      403: 'DENIED',
      409: 'STALE',
      422: 'INVALID',
      400: 'INVALID',
    };
    message.value = known[status] || (sending ? 'UNCERTAIN' : 'ERROR');
  } finally {
    if (current === generation) busy.value = false;
  }
}
function load() {
  reset();
  receipts.value = [];
  area.value = '';
  operation.value = '';
  actions.value = [];
  speechReference.value = '';
  open.value = true;
  perform(
    signal => API.brdOperations(props.accountId, unit.value, signal),
    data => {
      if (unit.value && String(data.unit_id) !== String(unit.value))
        throw new Error('unit');
      units.value = data.units;
      receipts.value = data.receipts || [];
      const allowed = resources[props.resource] || [];
      actions.value = (data.actions || []).filter(item =>
        operator.value
          ? item.operator === true && /^A[0-9]{3}$/.test(item.id)
          : !item.operator &&
            (props.resource === 'pabx' || allowed.includes(item.area))
      );
      if (
        operator.value &&
        !units.value.some(item => String(item.id) === String(unit.value))
      )
        throw new Error('unit');
      if (!units.value.length || (unit.value && !actions.value.length))
        message.value = 'DENIED';
    }
  );
}
watch(
  () => [props.accountId, props.resource, props.operatorUnit],
  () => {
    close();
    if (operator.value && props.operatorUnit) {
      unit.value = props.operatorUnit;
      load();
    }
  },
  { immediate: true, flush: 'sync' }
);
async function upload(event, key) {
  const file = event.target.files[0];
  const current = generation;
  input.value[key] = '';
  if (!file) return;
  loadingFile.value = true;
  try {
    if (file.size > 131072) throw new Error('file');
    const text = await file.text();
    if (current === generation) input.value[key] = text;
  } catch {
    if (current === generation) {
      message.value = 'INVALID';
      event.target.value = '';
    }
  } finally {
    if (current === generation) loadingFile.value = false;
  }
}
function checkReceipt(entry) {
  if (busy.value || review.value || !entry.checkable) return;
  const body = {
    receipt_id: entry.id,
    unit_id: unit.value,
    operation: operation.value,
  };
  perform(
    signal => API.runBrdOperation(props.accountId, body, signal),
    data => {
      if (
        data.receipt_id !== entry.id ||
        !['accepted', 'confirmed', 'uncertain'].includes(data.state)
      )
        throw new Error('receipt');
      entry.state = data.state;
      entry.checkable = data.state !== 'confirmed';
      message.value = data.state.toUpperCase();
    }
  );
}
function submit(confirm = false) {
  if (
    busy.value ||
    !action.value ||
    loadingFile.value ||
    (confirm && !review.value) ||
    (!confirm && review.value)
  )
    return;
  result.value = null;
  const body = { unit_id: unit.value, operation: operation.value };
  try {
    const values = { ...input.value };
    fields.value.forEach(([key]) => {
      if (fixed(key)) values[key] = action.value.customer;
    });
    body.brd_input = serialize(action.value.fields, values);
    if (operation.value === 'C055')
      body.brd_input.arquive = speechReference.value;
  } catch {
    message.value = 'INVALID';
    return;
  }
  if (operator.value && props.operatorSession)
    body.operator_session = props.operatorSession;
  else if (operator.value && code.value) body.two_factor_code = code.value;
  code.value = '';
  if (confirm) body.confirmation = { ...review.value, confirm: true };
  perform(
    signal => API.runBrdOperation(props.accountId, body, signal),
    data => {
      if (data.state === 'review' && writing.value && !confirm) {
        const { revision, nonce, expires } = data;
        review.value = { revision, nonce, expires };
        return;
      }
      if (data.state === 'observed' && !writing.value) {
        if (operation.value === 'C011') input.value = {};
        result.value = data;
        return;
      }
      if (
        !confirm ||
        !['accepted', 'confirmed', 'uncertain'].includes(data.state)
      )
        throw new Error('result');
      review.value = null;
      input.value = {};
      if (operation.value === 'A055' && data.state === 'confirmed')
        importStatus.value = data.imported === true;
      if (operation.value === 'C054')
        speechReference.value = data.speech_reference || '';
      if (operation.value === 'C055') speechReference.value = '';
      if (data.receipt_id) {
        receipts.value.unshift({
          id: data.receipt_id,
          operation: operation.value,
          state: data.state,
          checkable: data.checkable,
        });
        receipts.value = receipts.value.slice(0, 10);
      }
      message.value = data.state.toUpperCase();
    },
    confirm
  );
}
</script>

<template>
  <section
    class="mb-3 rounded-xl border border-n-weak bg-n-solid-1 p-3 text-sm"
  >
    <button
      v-if="!operator"
      type="button"
      class="flex w-full items-center gap-2 font-semibold text-n-blue-11"
      :aria-expanded="open"
      @click="open ? close() : load()"
    >
      <span class="i-lucide-sliders-horizontal size-4" />
      <span>{{ t('JRC_CONTACT_CENTER.BRD_SUITE.TITLE') }}</span>
      <span
        class="ms-auto size-4"
        :class="open ? 'i-lucide-chevron-up' : 'i-lucide-chevron-down'"
      />
    </button>
    <template v-if="open">
      <OperatorActions
        v-if="operator && !action && actions.length"
        :actions="actions"
        :receipts="receipts"
        @select="chooseOperator"
      />
      <div
        v-if="operator && !busy && !actions.length"
        class="space-y-2 rounded-lg bg-n-slate-2 p-3 text-sm"
      >
        <p v-if="message === 'DENIED'">
          {{ desk('MISSING') }} {{ desk('PREREQ') }}
        </p>
        <button class="text-n-blue-11 underline" type="button" @click="load">
          {{ desk('RETRY') }}
        </button>
      </div>
      <div v-if="operator && action" class="mb-3 space-y-2">
        <button
          type="button"
          :disabled="busy"
          class="inline-flex items-center gap-1 text-n-blue-11"
          @click="chooseOperator(null)"
        >
          <span class="i-lucide-arrow-left size-4" />{{ desk('BACK') }}
        </button>
        <p class="m-0 text-xs font-medium text-n-slate-11">
          {{ [area, operation].join(' · ') }}
        </p>
        <h2 class="m-0 text-lg font-bold">{{ action.title }}</h2>
        <p
          v-if="isDid && writing"
          class="rounded-lg bg-n-blue-2 p-3 text-n-blue-11"
        >
          {{ desk(operation === 'A055' ? 'DID_HINT' : 'DID_EDIT') }}
        </p>
        <p
          v-if="['A048', 'A049', 'A050', 'A051'].includes(operation)"
          class="text-n-amber-11"
        >
          {{ desk('CONTEXT') }}
        </p>
      </div>
      <p v-if="!operator" class="my-2 text-xs text-n-slate-11">
        {{ tr('INFO') }}
      </p>
      <div v-if="!operator" class="grid gap-3 md:grid-cols-3">
        <label>
          <span>{{ tr('UNIT') }}</span>
          <select v-model="unit" :disabled="busy" @change="load">
            <option value="">{{ tr('SELECT') }}</option>
            <option v-for="item in units" :key="item.id" :value="item.id">
              {{ item.name }}
            </option>
          </select>
        </label>
        <label>
          <span>{{ tr('AREA') }}</span>
          <select v-model="area" :disabled="busy || !unit">
            <option value="">{{ tr('SELECT') }}</option>
            <option v-for="item in areas" :key="item" :value="item">
              {{ item }}
            </option>
          </select>
        </label>
        <label>
          <span>{{ tr('OPERATION') }}</span>
          <select v-model="operation" :disabled="busy || !area">
            <option value="">{{ tr('SELECT') }}</option>
            <option v-for="item in options" :key="item.id" :value="item.id">
              {{ item.title }}
            </option>
          </select>
        </label>
      </div>
      <form
        v-if="action"
        :key="operation"
        autocomplete="off"
        @submit.prevent="submit()"
      >
        <p
          v-if="operator"
          class="mb-2 rounded-lg bg-n-amber-2 p-2 text-n-amber-11"
        >
          {{ tr('GLOBAL') }}
        </p>
        <fieldset
          class="grid gap-x-3 md:grid-cols-3"
          :disabled="busy || loadingFile"
        >
          <label v-if="operator && !operatorSession">
            {{ tr('OTP') }}
            <input
              v-model="code"
              type="password"
              autocomplete="one-time-code"
              inputmode="numeric"
              pattern="[0-9]{6}"
              maxlength="6"
            />
          </label>
          <label v-for="[key, kind] in fields" :key="key">
            {{
              fixed(key)
                ? desk('CUSTOMER')
                : isDid && didLabels[key]
                  ? desk(didLabels[key])
                  : fieldName(key)
            }}<span v-if="action.required?.includes(key)">{{
              tr('REQUIRED')
            }}</span>
            <span v-if="key === 'arquive'" class="block text-xs">{{
              tr(speechReference ? 'READY' : 'NEED_SPEECH')
            }}</span>
            <input v-else-if="fixed(key)" :value="action.customer" readonly />
            <select
              v-else-if="choices(key, kind)"
              v-model="input[key]"
              :required="action.required?.includes(key)"
            >
              <option value="">{{ tr('SELECT') }}</option>
              <option
                v-for="item in choices(key, kind)"
                :key="item"
                :value="item"
              >
                {{ optionName(key, item) }}
              </option>
            </select>
            <input
              v-else-if="kind === 'file'"
              type="file"
              :required="action.required?.includes(key)"
              :accept="key === 'key' ? '.asc,.pub,.key' : '.csv,.txt'"
              @change="upload($event, key)"
            />
            <textarea
              v-else-if="['object', 'array'].includes(kind)"
              v-model="input[key]"
              :required="action.required?.includes(key)"
              :placeholder="tr(kind.toUpperCase())"
            />
            <input
              v-else
              v-model="input[key]"
              :required="action.required?.includes(key)"
              :type="inputType(kind)"
              :pattern="
                isDid && key === 'alias' ? '[+]?[0-9]{5,20}' : undefined
              "
              :step="kind === 'number' ? 'any' : undefined"
              :autocomplete="kind === 'private' ? 'new-password' : 'off'"
            />
          </label>
        </fieldset>
        <div v-if="review" class="rounded-lg bg-n-amber-2 p-3">
          <strong>{{ action.title }}</strong>
          <p>{{ tr('WARNING') }}</p>
          <p v-if="operation === 'C082'">{{ tr('ROTATE') }}</p>
          <p v-if="operation === 'C083'">{{ tr('ENCRYPTION') }}</p>
          <button type="button" class="me-3" :disabled="busy" @click="reset">
            {{ tr('CANCEL') }}
          </button>
          <button
            type="button"
            class="rounded-lg bg-n-ruby-9 px-3 py-2 text-white"
            :disabled="busy"
            @click="submit(true)"
          >
            {{ tr('CONFIRM') }}
          </button>
        </div>
        <button
          v-else
          type="submit"
          class="rounded-lg bg-n-blue-9 px-3 py-2 text-white"
          :disabled="busy || loadingFile"
        >
          {{ tr(writing ? 'REVIEW' : 'QUERY') }}
        </button>
      </form>
      <p v-if="busy || message" class="mt-2" role="status">
        {{ tr(busy ? 'LOADING' : message) }}
      </p>
      <p
        v-if="importStatus !== null"
        role="status"
        class="mt-2 rounded-lg bg-n-blue-2 p-3 text-n-blue-11"
      >
        {{ desk(importStatus ? 'IMPORTED' : 'NOT_IMPORTED') }}
      </p>
      <details v-if="history.length" class="mt-3 text-xs">
        <summary class="cursor-pointer font-semibold">
          {{ tr('HISTORY') }}
        </summary>
        <div
          v-for="entry in history"
          :key="entry.id"
          class="flex flex-wrap items-center gap-2 border-b border-n-weak py-2"
        >
          <strong>{{ '#' + entry.id }}</strong>
          <time v-if="entry.at" :datetime="entry.at">{{
            new Date(entry.at).toLocaleString('pt-BR')
          }}</time>
          <span>{{ tr(entry.state.toUpperCase()) }}</span>
          <button
            v-if="entry.checkable"
            type="button"
            class="text-n-blue-11 underline"
            :disabled="busy || !!review"
            @click="checkReceipt(entry)"
          >
            {{ tr('CHECK') }}
          </button>
        </div>
      </details>
      <BrdResults v-if="result" :result="result" />
    </template>
  </section>
</template>
