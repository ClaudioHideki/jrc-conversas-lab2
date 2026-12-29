<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import BrdMenuMap from './BrdMenuMap.vue';
const props = defineProps({
  resource: { type: String, required: true },
  choices: { type: Object, required: true },
  initialSource: { type: [String, Number], default: '' },
  lockSource: Boolean,
  sourceOptions: { type: Array, default: null },
  initialNumber: { type: [String, Number], default: '' },
  modelValue: { type: Object, required: true },
});
const emit = defineEmits(['update:modelValue']);
const { t } = useI18n();
const translate = scope => key => t(`JRC_CONTACT_CENTER.${scope}.${key}`);
const label = translate('PABX_PUBLICATION');
const category = translate('PABX_CATALOG');
const menu = translate('IVR_DESK');
const routeTypes = ['extensions', 'queues', 'ivr', 'hangup', 'hours'];
const menuKeys = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '99'];
const input =
  'mb-0 mt-1 w-full rounded-lg border border-blue-200 bg-transparent p-2 text-sm dark:border-blue-700 dark:bg-slate-900';
const form = ref({ ...props.modelValue });
const options = computed(
  () => props.sourceOptions || props.choices[props.resource] || []
);
const source = computed(() =>
  options.value.find(row => row.id === form.value.source)
);
const types = computed(() =>
  props.resource === 'numbers'
    ? ['extensions', 'queues', 'audio', 'ivr']
    : ['extensions', 'queues']
);
const linked = type =>
  (props.choices[type] || []).filter(
    row =>
      row.external_id &&
      !(type === props.resource && row.id === form.value.source) &&
      (type !== 'audio' || row.kind === 'aud')
  );
const local = (type, id, sourceId) => {
  const matches = linked(type).filter(
    row =>
      String(row.external_id) === String(id) &&
      (type !== props.resource || row.id !== sourceId)
  );
  return matches.length === 1 ? matches[0].id : '';
};
const queueFields = {
  strategy: ['ringall', 'random', 'rrmemory', 'linear'],
  wait: ['0', '15', '45', '90', '120', '180'],
  position: ['yes', 'no'],
  busy: ['0', '1'],
  music: ['default', 'not', 'custom'],
  record: ['0', '1'],
};
const blocks = ['bloqfixo', 'bloqcel', 'bloqinterno'];
const periodGroups = [
  { suffix: '', key: 'WEEK', days: [1, 2, 3, 4, 5] },
  { suffix: '_saturday', key: 'SAT', days: [6] },
  { suffix: '_sunday', key: 'SUN', days: [0] },
];
const exits = ref(null);
function focusKey(index) {
  exits.value?.querySelectorAll('[data-ivr-key]')[index]?.focus();
}
function makeRoute(row = {}, sourceId = '') {
  if (row.unconfirmed) return { key: row.key, type: '', target: '' };
  if (row.redirect === 'F' && !row.id)
    return { key: row.key, type: 'hangup', target: '' };
  const type =
    { R: 'extensions', Q: 'queues', U: 'ivr', H: 'hours' }[row.redirect] || '';
  return {
    key: row.key == null ? '' : String(row.key),
    type,
    target: local(type, row.id, sourceId),
  };
}
function begin(id = '') {
  const row = options.value.find(entry => entry.id === id);
  const values = { source: id };
  switch (props.resource) {
    case 'extensions':
      Object.assign(values, {
        extension: row?.name || '',
        name: row?.label || '',
        trunk: '',
        area: '',
        bloqfixo: '1',
        bloqcel: '1',
        bloqinterno: '1',
        bloqintl: '1',
      });
      break;
    case 'audio':
      Object.assign(values, {
        kind: row?.kind || 'aud',
        name: row?.name || '',
        asset: '',
      });
      break;
    case 'hours':
      Object.assign(values, { name: row?.name || '', days: [] });
      (row?.periods || []).forEach(period => {
        const days = period.days.split(',').map(Number);
        const group = periodGroups.find(g =>
          days.every(day => g.days.includes(day))
        );
        if (!group) return;
        values.days.push(...days);
        values['start' + group.suffix] = period.start.slice(0, 5);
        values['end' + group.suffix] = period.end.slice(0, 5);
      });
      break;
    case 'ivr':
      Object.assign(values, {
        name: row?.name || '',
        audio: local('audio', row?.audio_id),
        timeout: row ? (row.timeout ?? '') : '5',
        repeat: row ? (row.repeat ?? '') : '2',
        ddr: row ? (row.ddr ?? '') : '0',
        routes: row?.options?.length
          ? row.options.map(route => makeRoute(route, id))
          : [makeRoute()],
      });
      break;
    case 'queues':
      Object.assign(values, {
        extension: /^\d{3,4}$/.test(props.initialNumber)
          ? String(props.initialNumber)
          : '',
        members: [],
        strategy: '',
        record: '',
        music: '',
        wait: '',
        busy: '',
        position: '',
        audio: '',
        destination: '',
        target: '',
      });
      break;
    default:
      Object.assign(values, { destination: '', target: '' });
  }
  form.value = values;
}
watch(form, value => emit('update:modelValue', value), {
  deep: true,
  flush: 'sync',
});
begin(props.initialSource);
const duplicateKeys = computed(() => {
  const keys = (form.value.routes || [])
    .map(route => String(route.key))
    .filter(Boolean);
  return new Set(keys).size !== keys.length;
});
const pendingRoute = computed(() =>
  form.value.routes?.some(
    route => !route.type || (route.type !== 'hangup' && !route.target)
  )
);
function chooseType(route, type) {
  if (route.type === type) return;
  route.type = type;
  route.target = '';
}
</script>

<template>
  <div class="space-y-3">
    <label v-if="!lockSource" class="block font-semibold">
      {{ label('SOURCE') }}
      <select
        v-model="form.source"
        data-source
        :class="input"
        :required="['numbers', 'queues'].includes(resource)"
        @change="begin(form.source)"
      >
        <option
          v-if="['numbers', 'queues'].includes(resource)"
          value=""
          disabled
        >
          {{ label('CHOOSE') }}
        </option>
        <option v-else value="">{{ label('NEW') }}</option>
        <option v-for="row in options" :key="row.id" :value="row.id">
          {{ row.name }} ·
          {{ row.external_id ? '#' + row.external_id : label('NEW') }}
        </option>
      </select>
    </label>
    <p v-if="!options.length && resource !== 'ivr'" class="text-xs">
      {{ label(resource === 'queues' ? 'EMPTY_QUEUE' : 'EMPTY') }}
    </p>
    <p
      class="rounded-lg bg-blue-50 p-3 text-sm text-blue-900 dark:bg-blue-950 dark:text-blue-100"
    >
      {{ label('HINT_' + resource) }}
    </p>
    <div
      class="grid gap-3"
      :class="
        resource === 'ivr'
          ? 'sm:grid-cols-2 lg:grid-cols-[2fr_1fr_1fr_1fr]'
          : 'md:grid-cols-2'
      "
    >
      <label
        v-if="!['queues', 'numbers'].includes(resource)"
        :class="{ 'sm:col-span-full': resource === 'ivr' }"
        >{{ resource === 'ivr' ? menu('NAME') : label('NAME')
        }}<input
          v-model.trim="form.name"
          :class="input"
          data-name
          maxlength="80"
          required
      /></label>
      <label v-if="resource === 'extensions' || resource === 'queues'"
        >{{ label('EXTENSION')
        }}<input
          v-model="form.extension"
          :readonly="resource === 'extensions' && !!source"
          :class="input"
          inputmode="numeric"
          pattern="[0-9]{3,4}"
          required
      /></label>
      <template v-if="resource === 'extensions'">
        <label
          >{{ label('AREA')
          }}<input
            v-model="form.area"
            inputmode="numeric"
            pattern="[0-9]{2}"
            :class="input"
            required
        /></label>
        <label
          >{{ label('TRUNK')
          }}<select v-model="form.trunk" :class="input" required>
            <option disabled value="">{{ label('CHOOSE') }}</option>
            <option v-for="id in choices.trunks" :key="id" :value="id">
              #{{ id }}
            </option>
          </select></label
        >
        <label v-for="key in blocks" :key="key">
          {{ label(key) }}
          <select v-model="form[key]" :class="input">
            <option value="1">{{ label('BLOCK') }}</option>
            <option value="0">{{ label('ALLOW') }}</option>
          </select>
        </label>
      </template>
      <label
        v-if="
          resource === 'audio' &&
          form.kind === 'moh' &&
          choices.categories?.length
        "
      >
        {{ label('BRD_CATEGORY') }}
        <select v-model="form.category" :class="input">
          <option value="">{{ label('CHOOSE') }}</option>
          <option v-for="id in choices.categories" :key="id" :value="id">
            {{ '#' + id }}
          </option>
        </select>
      </label>
      <template v-if="resource === 'audio' && !source">
        <label
          >{{ label('KIND')
          }}<select v-model="form.kind" :class="input">
            <option value="aud">{{ label('AUD') }}</option>
            <option value="moh">{{ label('MOH') }}</option>
          </select></label
        >
        <label
          >{{ label('MEDIA')
          }}<select v-model="form.asset" :class="input" required>
            <option value="" disabled>{{ label('CHOOSE') }}</option>
            <option
              v-for="asset in choices.media"
              :key="asset.id"
              :value="asset.id"
            >
              {{ asset.name }} · {{ label('VERSION') }} {{ asset.version }}
            </option>
          </select></label
        >
        <span v-if="!choices.media.length">{{ label('NO_MEDIA') }}</span>
      </template>
      <template v-if="resource === 'queues'">
        <label v-for="(values, key) in queueFields" :key="key">
          {{ label(key) }}
          <select v-model="form[key]" required :class="input">
            <option disabled value="">{{ label('CHOOSE') }}</option>
            <option
              v-for="id in key === 'music' ? choices.categories : []"
              :key="id"
              :value="id"
            >
              {{ label('BRD_CATEGORY') + ' #' + id }}
            </option>
            <option v-for="choice in values" :key="choice" :value="choice">
              {{ key === 'wait' ? choice : label('V_' + choice) }}
            </option>
          </select>
        </label>
        <div class="md:col-span-2">
          <strong>{{ label('MEMBERS') }}</strong>
          <div class="mt-2 flex max-h-48 flex-wrap gap-3 overflow-auto">
            <label
              v-for="item in linked('extensions')"
              :key="item.id"
              class="inline-flex items-center gap-2"
              ><input
                v-model="form.members"
                type="checkbox"
                :value="item.id"
              />{{
                item.label?.startsWith(item.name + ' - ')
                  ? item.label
                  : [item.name, item.label].filter(Boolean).join(' · ')
              }}</label
            >
            <span v-if="!linked('extensions').length">{{
              label('EMPTY')
            }}</span>
          </div>
        </div>
      </template>
      <label v-if="resource === 'ivr' || resource === 'queues'"
        >{{ resource === 'ivr' ? menu('GREETING') : category('audio')
        }}<select
          v-model="form.audio"
          :required="resource === 'ivr'"
          :class="input"
        >
          <option value="">
            {{ label(resource === 'ivr' ? 'CHOOSE' : 'NONE') }}
          </option>
          <option
            v-for="item in linked('audio')"
            :key="item.id"
            :value="item.id"
          >
            {{ item.name }}
          </option>
        </select></label
      >
      <template
        v-if="
          resource === 'numbers' ||
          (resource === 'queues' && form.wait && form.wait !== '0')
        "
      >
        <label
          >{{ label('DESTINATION')
          }}<select
            v-model="form.destination"
            data-destination
            required
            :class="input"
            @change="form.target = ''"
          >
            <option value="" disabled>{{ label('CHOOSE') }}</option>
            <option v-for="type in types" :key="type" :value="type">
              {{ category(type) }}
            </option>
          </select></label
        >
        <label
          >{{ label('TARGET')
          }}<select v-model="form.target" data-target :class="input" required>
            <option value="" disabled>{{ label('CHOOSE') }}</option>
            <option
              v-for="item in linked(form.destination)"
              :key="item.id"
              :value="item.id"
            >
              {{ item.name }} · #{{ item.external_id }}
            </option>
          </select></label
        >
      </template>
      <template v-if="resource === 'ivr'">
        <label>
          {{ menu('TIMEOUT') }}
          <select v-model="form.timeout" required :class="input">
            <option disabled value="">{{ label('CHOOSE') }}</option>
            <option v-for="n in 10" :key="n" :value="String(n)">{{ n }}</option>
          </select>
        </label>
        <label>
          {{ menu('REPEAT') }}
          <select v-model="form.repeat" required :class="input">
            <option disabled value="">{{ label('CHOOSE') }}</option>
            <option v-for="n in 5" :key="n" :value="String(n)">{{ n }}</option>
          </select>
        </label>
        <label
          >{{ label('DDR')
          }}<select v-model="form.ddr" required :class="input">
            <option disabled value="">{{ label('CHOOSE') }}</option>
            <option value="0">{{ label('V_no') }}</option>
            <option value="1">{{ label('V_yes') }}</option>
          </select></label
        >
      </template>
    </div>
    <section v-if="resource === 'ivr'" ref="exits" class="space-y-3">
      <header
        class="flex flex-wrap items-center justify-between gap-2 border-t border-blue-100 pt-3"
      >
        <h3 class="text-base font-bold">{{ menu('OPTIONS') }}</h3>
        <button
          type="button"
          class="inline-flex items-center gap-2 rounded-lg bg-blue-700 px-3 py-2 font-semibold text-white disabled:opacity-40"
          :disabled="form.routes.length >= 11"
          data-add-key
          @click="form.routes.push(makeRoute())"
        >
          <span class="i-lucide-plus size-4" />{{ menu('ADD') }}
        </button>
      </header>
      <p v-if="duplicateKeys" role="alert" class="text-red-700">
        {{ menu('DUPLICATE') }}
      </p>
      <p
        v-if="source && pendingRoute"
        role="status"
        class="rounded-lg bg-amber-50 p-3 text-amber-950"
      >
        {{ menu('UNRESOLVED') }}
      </p>
      <div
        v-for="(route, index) in form.routes"
        :key="index"
        data-ivr-option
        class="grid items-start gap-3 rounded-xl border border-blue-100 bg-blue-50/40 p-3 sm:grid-cols-[6rem_1fr_auto] dark:border-blue-900 dark:bg-blue-950/30"
      >
        <label class="font-semibold"
          >{{ menu('OPTION') }}
          <select v-model="route.key" data-ivr-key :class="input" required>
            <option value="" disabled>{{ label('CHOOSE') }}</option>
            <option
              v-for="digit in menuKeys"
              :key="digit"
              :value="digit"
              :disabled="
                form.routes.some(
                  (item, i) => i !== index && String(item.key) === digit
                )
              "
            >
              {{ digit }}
            </option>
          </select>
        </label>
        <fieldset class="m-0 min-w-0 space-y-1 border-0 p-0">
          <legend class="sr-only">{{ menu('DEST') }} {{ route.key }}</legend>
          <div
            v-for="type in routeTypes"
            :key="type"
            class="grid items-center gap-1 sm:grid-cols-[10.5rem_1fr]"
          >
            <label
              class="flex cursor-pointer items-center gap-2 text-sm font-medium"
            >
              <input
                type="radio"
                :name="'ivr-type-' + index"
                class="!m-0 accent-blue-700"
                required
                :value="type"
                :checked="route.type === type"
                @change="chooseType(route, type)"
              />
              {{ menu(type) }}
            </label>
            <select
              v-if="type !== 'hangup'"
              :aria-label="menu(type) + ' · ' + route.key"
              :disabled="route.type !== type"
              :required="route.type === type"
              :value="route.type === type ? route.target : ''"
              class="!my-0 disabled:opacity-50"
              :class="input"
              @change="
                route.target =
                  linked(type).find(x => String(x.id) === $event.target.value)
                    ?.id || ''
              "
            >
              <option value="" disabled>
                {{ linked(type).length ? label('CHOOSE') : menu('NO_TARGET') }}
              </option>
              <option
                v-for="item in linked(type)"
                :key="item.id"
                :value="item.id"
              >
                {{ item.name }} {{ item.label }} · #{{ item.external_id }}
              </option>
              <option
                v-for="item in choices.unavailable?.[type]"
                :key="'pending-' + item.id"
                disabled
                value=""
              >
                {{ t('JRC_CONTACT_CENTER.PABX_CATALOG.ROUTE_DISABLED', item) }}
              </option>
            </select>
            <span
              v-else
              class="rounded-lg border border-blue-100 p-2 text-sm"
              :class="{ 'opacity-50': route.type !== type }"
              >{{ label('HANGUP') }}</span
            >
          </div>
        </fieldset>
        <button
          type="button"
          :disabled="form.routes.length === 1"
          class="inline-flex items-center gap-1 rounded-lg p-2 text-red-700 hover:bg-red-50 disabled:opacity-40"
          :aria-label="label('REMOVE') + ' ' + route.key"
          :title="label('REMOVE')"
          data-remove-key
          @click="form.routes.splice(index, 1)"
        >
          <span class="i-lucide-circle-minus size-5" />
        </button>
      </div>
      <BrdMenuMap :draft="form" :choices="choices" @focus="focusKey" />
    </section>
    <div v-if="resource === 'hours'" class="space-y-3">
      <div
        v-for="group in periodGroups"
        :key="group.key"
        class="space-y-2 rounded-lg border border-blue-100 p-3"
      >
        <div class="flex flex-wrap gap-3">
          <label
            v-for="day in group.days"
            :key="day"
            class="inline-flex items-center gap-2"
            ><input v-model="form.days" type="checkbox" :value="day" />{{
              label('DAY_' + day)
            }}</label
          >
        </div>
        <div
          v-if="group.days.some(day => form.days.includes(day))"
          class="grid gap-2 md:grid-cols-2"
        >
          <label
            >{{ label('START')
            }}<input
              v-model="form['start' + group.suffix]"
              :class="input"
              type="time"
              required
          /></label>
          <label
            >{{ label('END')
            }}<input
              v-model="form['end' + group.suffix]"
              :class="input"
              type="time"
              required
          /></label>
        </div>
      </div>
    </div>
  </div>
</template>
