<script setup>
import { computed } from 'vue';
const props = defineProps({
  field: { type: Object, required: true },
  modelValue: { default: undefined },
  enforceRequired: { type: Boolean, default: true },
});
const emit = defineEmits(['update:modelValue']);
const inputType = computed(
  () =>
    ({
      integer: 'number',
      decimal: 'number',
      money: 'number',
      date: 'date',
      datetime: 'datetime-local',
      email: 'email',
      url: 'url',
      phone: 'tel',
    })[props.field.type] || 'text'
);
const required = computed(
  () => props.enforceRequired && props.field.required === true
);
const displayedValue = computed(() =>
  props.field.type === 'datetime' && props.modelValue
    ? new Date(
        Date.parse(props.modelValue) -
          new Date(props.modelValue).getTimezoneOffset() * 60000
      )
        .toISOString()
        .slice(0, 16)
    : (props.modelValue ?? '')
);
const update = event => {
  const { value, valueAsNumber } = event.target;
  let result = value;
  if (inputType.value === 'number')
    result = value === '' ? null : valueAsNumber;
  if (props.field.type === 'datetime' && value)
    result = new Date(value).toISOString();
  emit('update:modelValue', result);
};
</script>

<template>
  <label class="grid min-w-0 gap-1 text-sm">
    {{ field.name }}
    <span v-if="field.help" class="text-xs text-n-slate-11">{{
      field.help
    }}</span>
    <select
      v-if="field.type === 'boolean'"
      :aria-label="field.name"
      :value="String(modelValue ?? '')"
      :required="required"
      @change="
        emit(
          'update:modelValue',
          $event.target.value === '' ? null : $event.target.value === 'true'
        )
      "
    >
      <option value="">—</option>
      <option value="true">
        {{ $t('JRC_SERVICE_DESK.ASSET_CATALOG.yes') }}
      </option>
      <option value="false">
        {{ $t('JRC_SERVICE_DESK.ASSET_CATALOG.no') }}
      </option>
    </select>
    <select
      v-else-if="field.type === 'multi_select'"
      :aria-label="field.name"
      multiple
      :required="required"
      @change="
        emit(
          'update:modelValue',
          Array.from($event.target.selectedOptions, option => option.value)
        )
      "
    >
      <option
        v-for="option in field.options"
        :key="option"
        :value="option"
        :selected="modelValue?.includes(option)"
      >
        {{ option }}
      </option>
    </select>
    <select
      v-else-if="field.type === 'select'"
      :aria-label="field.name"
      :value="modelValue ?? ''"
      :required="required"
      @change="update"
    >
      <option value="">—</option>
      <option v-for="option in field.options" :key="option" :value="option">
        {{ option }}
      </option>
    </select>
    <textarea
      v-else-if="field.type === 'long_text'"
      :aria-label="field.name"
      :value="displayedValue"
      maxlength="4000"
      :required="required"
      @input="update"
    />
    <input
      v-else
      :aria-label="field.name"
      :type="inputType"
      :value="displayedValue"
      :step="field.type === 'integer' ? 1 : 'any'"
      :inputmode="field.type.endsWith('_reference') ? 'numeric' : undefined"
      :pattern="
        field.type.endsWith('_reference') ? '[1-9][0-9]{0,18}' : undefined
      "
      maxlength="400"
      :required="required"
      @input="update"
    />
  </label>
</template>
