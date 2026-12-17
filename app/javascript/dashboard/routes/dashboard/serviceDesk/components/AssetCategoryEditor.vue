<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import AssetFieldInput from './AssetFieldInput.vue';

const props = defineProps({
  category: { type: Object, default: null },
  categories: { type: Array, required: true },
  startField: { type: Boolean, default: false },
  busy: { type: Boolean, default: false },
});
const emit = defineEmits(['save', 'cancel']);
const { t } = useI18n();
const label = key => t(`JRC_SERVICE_DESK.ASSET_CATALOG.${key}`);
const icons = [
  'box',
  'smartphone',
  'laptop',
  'server',
  'monitor',
  'tablet',
  'headphones',
  'keyboard',
  'mouse',
  'webcam',
  'plug',
  'printer',
  'router',
  'camera',
];
const colors = ['blue', 'green', 'amber', 'violet', 'slate'];
const tracking = ['individual', 'quantity', 'both'];
const statuses = [
  'in_use',
  'available',
  'stock',
  'reserved',
  'maintenance',
  'defective',
  'missing',
  'stolen',
  'inactive',
  'unusable',
  'disposed',
];
const transitionSource = ref('');
const setTransitionRule = (rules, enabled) => {
  const source = transitionSource.value;
  if (enabled) rules[source] = statuses.filter(status => status !== source);
  else delete rules[source];
};
const referenceTypes = [
  'user_reference',
  'company_reference',
  'team_reference',
  'unit_reference',
];
const fieldTypes = [
  'text',
  'long_text',
  'integer',
  'decimal',
  'money',
  'date',
  'datetime',
  'boolean',
  'select',
  'multi_select',
  'email',
  'phone',
  'url',
  ...referenceTypes,
  'attachment',
];
const flags = [
  'active',
  'required',
  'listed',
  'searchable',
  'filterable',
  'importable',
  'exportable',
];
const changeFieldType = field => {
  if (referenceTypes.includes(field.type) || field.type === 'attachment') {
    field.importable = false;
    field.default = null;
  }
  if (field.type === 'attachment') {
    flags
      .filter(flag => flag !== 'active')
      .forEach(flag => {
        field[flag] = false;
      });
  }
};
const properties = [
  'name',
  'description',
  'parent_id',
  'icon',
  'color',
  'tracking',
  'position',
  'active',
  'field_definitions',
];
const draft = ref({
  name: '',
  description: '',
  parent_id: '',
  icon: 'box',
  color: 'blue',
  tracking: 'individual',
  position: 0,
  active: true,
  ...Object.fromEntries(
    properties
      .filter(key => props.category?.[key] != null)
      .map(key => [key, props.category[key]])
  ),
  status_transitions: JSON.parse(
    JSON.stringify(props.category?.status_transitions || {})
  ),
  field_definitions: JSON.parse(
    JSON.stringify(props.category?.field_definitions || [])
  ),
});
const existingKeys = new Set(
  draft.value.field_definitions.map(field => field.key)
);
const expanded = ref(-1);
const dragged = ref(null);
const copiedField = ref('');
const availableParents = computed(() =>
  props.categories.filter(row => row.id !== props.category?.id && row.active)
);
const addField = (source = {}) => {
  draft.value.field_definitions.push({
    name: '',
    type: 'text',
    active: true,
    importable: true,
    exportable: true,
    ...source,
    key: '',
    options: [...(source.options || [])],
  });
  expanded.value = draft.value.field_definitions.length - 1;
};
const copyChoices = computed(() =>
  props.categories
    .filter(row => row.id !== props.category?.id)
    .flatMap(row =>
      (row.field_definitions || [])
        .filter(field => field.active !== false)
        .map(field => ({
          id: `${row.id}:${field.key}`,
          label: `${row.name} · ${field.name}`,
          field,
        }))
    )
);
const copyField = () => {
  const source = copyChoices.value.find(item => item.id === copiedField.value);
  if (!source) return;
  addField(source.field);
  if (
    !draft.value.field_definitions.some(field => field.key === source.field.key)
  )
    draft.value.field_definitions.at(-1).key = source.field.key;
  copiedField.value = '';
};
if (props.startField) addField();
const move = (from, to) => {
  if (
    from === null ||
    from === to ||
    to < 0 ||
    to >= draft.value.field_definitions.length
  )
    return;
  const [item] = draft.value.field_definitions.splice(from, 1);
  draft.value.field_definitions.splice(to, 0, item);
  expanded.value = to;
};
</script>

<template>
  <form
    class="grid gap-4 rounded-xl border border-n-weak bg-n-solid-1 p-4"
    @submit.prevent="emit('save', draft)"
  >
    <h3 class="text-base font-semibold">
      {{ label(category ? 'edit_category' : 'new_category') }}
    </h3>
    <div class="grid gap-3 sm:grid-cols-3">
      <label class="grid gap-1"
        >{{ label('name')
        }}<input
          v-model.trim="draft.name"
          :aria-label="label('name')"
          maxlength="100"
          required
      /></label>
      <label class="grid gap-1"
        >{{ label('description')
        }}<input
          v-model="draft.description"
          :aria-label="label('description')"
          maxlength="2000"
          type="text"
      /></label>
      <label class="grid gap-1">
        {{ label('parent') }}
        <select v-model="draft.parent_id">
          <option value="">{{ label('none') }}</option>
          <option v-for="row in availableParents" :key="row.id" :value="row.id">
            {{ row.name }}
          </option>
        </select>
      </label>
      <label class="grid gap-1"
        >{{ label('icon')
        }}<select v-model="draft.icon">
          <option v-for="icon in icons" :key="icon">{{ icon }}</option>
        </select></label
      >
      <label class="grid gap-1"
        >{{ label('color')
        }}<select v-model="draft.color">
          <option v-for="color in colors" :key="color" :value="color">
            {{ label(color) }}
          </option>
        </select></label
      >
      <label class="grid gap-1"
        >{{ label('tracking')
        }}<select v-model="draft.tracking">
          <option v-for="mode in tracking" :key="mode" :value="mode">
            {{ label(mode === 'quantity' ? 'quantity_mode' : mode) }}
          </option>
        </select></label
      >
      <label class="grid gap-1"
        >{{ label('position')
        }}<input
          v-model.number="draft.position"
          type="number"
          min="0"
          max="10000"
          required
      /></label>
      <label class="flex items-center gap-2"
        ><input v-model="draft.active" type="checkbox" />{{
          label('active')
        }}</label
      >
    </div>
    <details class="grid gap-2 border-t border-n-weak pt-3">
      <summary>{{ label('status_transitions') }}</summary>
      <label class="grid gap-1">
        {{ label('status_from') }}
        <select v-model="transitionSource">
          <option value="">{{ label('none') }}</option>
          <option v-for="status in statuses" :key="status" :value="status">
            {{ label(status) }}
          </option>
        </select>
      </label>
      <template v-if="transitionSource">
        <label class="flex items-center gap-2">
          <input
            type="checkbox"
            :checked="Object.hasOwn(draft.status_transitions, transitionSource)"
            @change="
              setTransitionRule(draft.status_transitions, $event.target.checked)
            "
          />
          {{ label('restrict_transitions') }}
        </label>
        <label
          v-if="draft.status_transitions[transitionSource]"
          class="grid gap-1"
        >
          {{ label('status_targets') }}
          <select v-model="draft.status_transitions[transitionSource]" multiple>
            <option
              v-for="status in statuses.filter(
                value => value !== transitionSource
              )"
              :key="status"
              :value="status"
            >
              {{ label(status) }}
            </option>
          </select>
        </label>
      </template>
    </details>
    <div class="flex items-center justify-between">
      <h4 class="font-semibold">{{ label('fields') }}</h4>
      <Button
        type="button"
        :label="label('add_field')"
        icon="i-lucide-plus"
        @click="addField()"
      />
    </div>
    <div v-if="copyChoices.length" class="flex flex-wrap items-end gap-2">
      <label class="grid gap-1">
        {{ label('copy_from_category') }}
        <select v-model="copiedField" :aria-label="label('copy_from_category')">
          <option value="">{{ label('none') }}</option>
          <option
            v-for="choice in copyChoices"
            :key="choice.id"
            :value="choice.id"
          >
            {{ choice.label }}
          </option>
        </select>
      </label>
      <Button
        type="button"
        variant="outline"
        :disabled="!copiedField"
        :label="label('copy_field')"
        @click="copyField"
      />
    </div>
    <section
      v-for="(field, index) in draft.field_definitions"
      :key="index"
      class="grid gap-2 rounded-lg border border-n-weak p-3"
      @dragover.prevent
      @drop.prevent="move(dragged, index)"
    >
      <div class="flex flex-wrap items-center gap-2">
        <button
          type="button"
          draggable="true"
          :aria-label="label('position')"
          @dragstart="dragged = index"
        >
          <span
            class="i-lucide-grip-vertical block size-4"
            aria-hidden="true"
          />
        </button>
        <button
          type="button"
          class="font-semibold text-n-blue-11"
          @click="expanded = expanded === index ? -1 : index"
        >
          {{ field.name || label('add_field') }}
        </button>
        <Button
          type="button"
          :label="label('duplicate')"
          size="sm"
          variant="ghost"
          @click="addField(field)"
        />
        <button
          v-if="!existingKeys.has(field.key)"
          type="button"
          class="text-n-ruby-11"
          @click="draft.field_definitions.splice(index, 1)"
        >
          {{ label('remove') }}
        </button>
      </div>
      <div v-show="expanded === index" class="grid gap-3 sm:grid-cols-3">
        <label class="grid gap-1"
          >{{ label('name')
          }}<input
            v-model.trim="field.name"
            :aria-label="label('name')"
            maxlength="100"
            required
        /></label>
        <label class="grid gap-1"
          >{{ label('key')
          }}<input
            v-model="field.key"
            :readonly="existingKeys.has(field.key)"
            pattern="[a-z][a-z0-9_]{0,63}"
            required
        /></label>
        <label class="grid gap-1"
          >{{ label('type')
          }}<select
            v-model="field.type"
            @change="changeFieldType(field)"
            :aria-label="label('type')"
            :disabled="existingKeys.has(field.key)"
          >
            <option v-for="type in fieldTypes" :key="type" :value="type">
              {{ label(type) }}
            </option>
          </select></label
        >
        <label
          v-for="part in ['description', 'help', 'group']"
          :key="part"
          class="grid gap-1"
          >{{ label(part)
          }}<input
            v-model="field[part]"
            :aria-label="label(part)"
            maxlength="400"
            type="text"
        /></label>
        <fieldset
          v-if="['select', 'multi_select'].includes(field.type)"
          class="grid gap-2 sm:col-span-3"
        >
          <legend>{{ label('options') }}</legend>
          <label
            v-for="(option, optionIndex) in field.options"
            :key="optionIndex"
          >
            <input
              v-model="field.options[optionIndex]"
              :aria-label="label('options')"
              maxlength="120"
              required
            />
          </label>
          <Button
            type="button"
            :label="label('add_option')"
            icon="i-lucide-plus"
            @click="(field.options ||= []).push('')"
          />
        </fieldset>
        <AssetFieldInput
          v-if="
            !referenceTypes.includes(field.type) && field.type !== 'attachment'
          "
          v-model="field.default"
          :field="{ ...field, name: label('default') }"
          :enforce-required="false"
        />
        <label
          v-for="flag in flags.filter(value =>
            field.type === 'attachment'
              ? value === 'active'
              : value !== 'importable' || !referenceTypes.includes(field.type)
          )"
          :key="flag"
          class="flex items-center gap-2"
        >
          <input v-model="field[flag]" type="checkbox" />{{ label(flag) }}
        </label>
      </div>
    </section>
    <div class="flex justify-end gap-2">
      <Button
        type="button"
        variant="ghost"
        :label="label('cancel')"
        @click="emit('cancel')"
      />
      <Button type="submit" :is-loading="busy" :label="label('save')" />
    </div>
  </form>
</template>
