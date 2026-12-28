<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import BrdMenuMap from './BrdMenuMap.vue';
const props = defineProps({
  resource: { type: String, required: true },
  choices: { type: Object, required: true },
  modelValue: { type: Object, required: true },
});
const emit = defineEmits(['update:modelValue']);
const { t } = useI18n();
const label = key => t(`JRC_CONTACT_CENTER.PABX_PUBLICATION.${key}`);
const category = key => t(`JRC_CONTACT_CENTER.PABX_CATALOG.${key}`);
const input =
  'mb-0 mt-1 w-full rounded-lg border border-blue-200 bg-transparent p-2 text-sm dark:border-blue-700 dark:bg-slate-900';
const form = ref({ ...props.modelValue });
const options = computed(() => props.choices[props.resource] || []);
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
const local = (type, id) =>
  linked(type).find(row => row.external_id === String(id))?.id || '';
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
function makeRoute(row = {}) {
  if (row.unconfirmed) return { key: row.key, type: '', target: '' };
  if (row.redirect === 'F' && !row.id)
    return { key: row.key, type: 'hangup', target: '' };
  const type = { R: 'extensions', Q: 'queues', U: 'ivr' }[row.redirect] || '';
  return { key: row.key || '', type, target: local(type, row.id) };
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
        timeout: row?.timeout || '5',
        repeat: row?.repeat || '2',
        ddr: row?.ddr || '0',
        routes: row?.options?.length
          ? row.options.map(makeRoute)
          : [makeRoute()],
      });
      break;
    case 'queues':
      Object.assign(values, {
        extension: '',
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
begin();
</script>

<template>
  <div class="space-y-3">
    <label class="block font-semibold"
      >{{ label('SOURCE') }}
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
    <p v-if="!options.length" class="text-xs">
      {{ label(resource === 'queues' ? 'EMPTY_QUEUE' : 'EMPTY') }}
    </p>
    <p
      class="rounded-lg bg-blue-50 p-3 text-sm text-blue-900 dark:bg-blue-950 dark:text-blue-100"
    >
      {{ label('HINT_' + resource) }}
    </p>
    <div class="grid gap-3 md:grid-cols-2">
      <label v-if="!['queues', 'numbers'].includes(resource)"
        >{{ label('NAME')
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
              />{{ item.name }} {{ item.label }}</label
            >
            <span v-if="!linked('extensions').length">{{
              label('EMPTY')
            }}</span>
          </div>
        </div>
      </template>
      <label v-if="resource === 'ivr' || resource === 'queues'"
        >{{ category('audio')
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
        <label
          >{{ label('TIMEOUT')
          }}<input
            v-model="form.timeout"
            type="number"
            min="1"
            max="10"
            :class="input"
            required
        /></label>
        <label
          >{{ label('REPEAT')
          }}<input
            v-model="form.repeat"
            type="number"
            min="1"
            max="5"
            :class="input"
            required
        /></label>
        <label
          >{{ label('DDR')
          }}<select v-model="form.ddr" :class="input">
            <option value="0">{{ label('V_no') }}</option>
            <option value="1">{{ label('V_yes') }}</option>
          </select></label
        >
      </template>
    </div>
    <div v-if="resource === 'ivr'" ref="exits" class="space-y-3">
      <BrdMenuMap :draft="form" :choices="choices" @focus="focusKey" />
      <div
        v-for="(route, index) in form.routes"
        :key="index"
        class="grid items-end gap-3 rounded-lg border border-blue-100 p-3 md:grid-cols-4"
      >
        <label
          >{{ label('KEY')
          }}<input
            v-model="route.key"
            data-ivr-key
            :class="input"
            pattern="([0-9]|99)"
            required
        /></label>
        <label
          >{{ label('DESTINATION')
          }}<select
            v-model="route.type"
            :class="input"
            required
            @change="route.target = ''"
          >
            <option disabled value="">{{ label('CHOOSE') }}</option>
            <option
              v-for="type in ['extensions', 'queues', 'ivr']"
              :key="type"
              :value="type"
            >
              {{ category(type) }}
            </option>
            <option value="hangup">{{ label('HANGUP') }}</option>
          </select></label
        >
        <label v-if="route.type !== 'hangup'"
          >{{ label('TARGET')
          }}<select v-model="route.target" :class="input" required>
            <option value="" disabled>{{ label('CHOOSE') }}</option>
            <option
              v-for="item in linked(route.type)"
              :key="item.id"
              :value="item.id"
            >
              {{ item.name }} · #{{ item.external_id }}
            </option>
          </select></label
        >
        <button
          type="button"
          :disabled="form.routes.length === 1"
          class="p-2 text-red-700 dark:text-red-300"
          @click="form.routes.splice(index, 1)"
        >
          {{ label('REMOVE') }}
        </button>
      </div>
      <button
        type="button"
        class="text-blue-700 dark:text-blue-300"
        :disabled="form.routes.length >= 11"
        @click="form.routes.push(makeRoute())"
      >
        {{ label('ADD') }}
      </button>
    </div>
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
