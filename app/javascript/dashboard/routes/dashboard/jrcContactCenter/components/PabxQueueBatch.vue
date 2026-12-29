<script setup>
import { computed, ref, watch } from 'vue';
import { usePabxCatalogLabel } from './usePabxCatalogLabel';

const props = defineProps({
  rows: { type: Array, required: true },
  units: { type: Array, required: true },
  available: { type: Array, required: true },
  saving: Boolean,
});
const emit = defineEmits(['cancel', 'save']);
const label = usePabxCatalogLabel();
function rowLabel(row) {
  return [
    row.name,
    '#' + row.id,
    row.number && label('QUEUE_NUMBER', { number: row.number }),
  ]
    .filter(Boolean)
    .join(' · ');
}
const unit = ref(props.units.length === 1 ? props.units[0].id : '');
const chosen = computed(() => props.units.find(item => item.id === unit.value));
const candidates = computed(() =>
  props.available.filter(item => item.unit_id === unit.value)
);
const selected = ref([]);
const targets = ref({});
const confirming = ref(false);
const limit = 50;
const entries = computed(() =>
  props.rows.filter(row => selected.value.includes(row.id))
);
const newCount = computed(
  () => entries.value.filter(row => targets.value[row.id] === 'new').length
);
const local = row =>
  candidates.value.find(item => item.id === targets.value[row.id]);
const valid = computed(() => {
  if (!chosen.value || !entries.value.length || entries.value.length > limit)
    return false;
  const ids = new Set();
  return entries.value.every(row => {
    if (targets.value[row.id] === 'new') return true;
    const match = local(row);
    if (!match || ids.has(match.id)) return false;
    ids.add(match.id);
    return true;
  });
});

watch(unit, () => {
  selected.value = [];
  targets.value = {};
  confirming.value = false;
});
function toggle(ids) {
  selected.value = ids;
  ids.forEach(id => {
    if (targets.value[id]) return;
    const row = props.rows.find(item => item.id === id);
    const matches = candidates.value.filter(
      item =>
        item.name.trim().toLocaleLowerCase() ===
        row.name.trim().toLocaleLowerCase()
    );
    if (matches.length === 1) targets.value[id] = matches[0].id;
    else if (!matches.length) targets.value[id] = 'new';
  });
}
function submit() {
  if (!valid.value || props.saving) return;
  if (!confirming.value) {
    confirming.value = true;
    return;
  }
  const items = entries.value.map(row => {
    const match = local(row);
    return {
      remote_id: row.id,
      revision: row.revision,
      mode: match ? 'link' : 'create',
      ...(match ? { queue_id: match.id, local_revision: match.revision } : {}),
    };
  });
  emit('save', { unit_id: unit.value, items });
}
</script>

<template>
  <form
    data-queue-batch
    class="space-y-3 rounded-xl border border-blue-200 bg-blue-50 p-4 dark:border-blue-800 dark:bg-slate-900"
    @submit.prevent="submit"
  >
    <div class="flex flex-wrap items-center justify-between gap-3">
      <strong>{{
        label(confirming ? 'BATCH_CHECK' : 'BATCH_TITLE', {
          count: entries.length,
        })
      }}</strong>
      <span v-if="confirming" class="font-semibold">{{ chosen.name }}</span>
      <label v-else class="flex flex-wrap items-center gap-2">
        {{ label('UNIT') }}
        <select
          v-model="unit"
          data-batch-unit
          required
          class="!m-0 rounded-lg border border-blue-200 bg-white p-2 text-sm dark:bg-slate-900"
        >
          <option disabled value="">{{ label('CHOOSE') }}</option>
          <option v-for="item in units" :key="item.id" :value="item.id">
            {{ item.name }}
          </option>
        </select>
      </label>
    </div>
    <p class="text-xs">{{ label('BATCH_NOTE') }}</p>
    <p v-if="confirming" class="font-medium text-blue-800 dark:text-blue-100">
      {{
        label('BATCH_TOTALS', {
          created: newCount,
          linked: entries.length - newCount,
        })
      }}
    </p>
    <label v-if="!confirming" class="flex items-center gap-2 font-semibold">
      <input
        type="checkbox"
        data-batch-all
        :checked="selected.length === Math.min(limit, rows.length)"
        :disabled="!unit"
        @change="
          toggle(
            $event.target.checked ? rows.slice(0, limit).map(row => row.id) : []
          )
        "
      />
      {{ label('BATCH_ALL', { count: Math.min(limit, rows.length) }) }}
    </label>
    <div
      class="max-h-80 divide-y divide-blue-100 overflow-auto rounded-lg bg-white dark:divide-blue-900 dark:bg-slate-950"
    >
      <div
        v-for="row in confirming ? entries : rows"
        :key="row.id"
        class="grid items-center gap-2 p-3 sm:grid-cols-2"
      >
        <label class="flex items-center gap-2 break-words">
          <input
            v-if="!confirming"
            type="checkbox"
            :data-batch-id="row.id"
            :checked="selected.includes(row.id)"
            :disabled="
              !unit || (selected.length >= limit && !selected.includes(row.id))
            "
            @change="
              toggle(
                $event.target.checked
                  ? [...selected, row.id]
                  : selected.filter(id => id !== row.id)
              )
            "
          />
          <span>{{ rowLabel(row) }}</span>
        </label>
        <span v-if="confirming" class="font-semibold">
          {{
            local(row)
              ? label('BATCH_LINK', {
                  name: local(row).name,
                  id: local(row).id,
                })
              : label('CREATE')
          }}
        </span>
        <select
          v-else-if="selected.includes(row.id)"
          v-model="targets[row.id]"
          :aria-label="label('DESTINATION') + ' · ' + row.name"
          :data-batch-target="row.id"
          required
          class="!m-0 w-full rounded-lg border border-blue-200 bg-transparent p-2 text-sm"
        >
          <option value="new">{{ label('CREATE') }}</option>
          <option v-for="item in candidates" :key="item.id" :value="item.id">
            {{ rowLabel(item) }}
          </option>
        </select>
      </div>
    </div>
    <p
      v-if="entries.length && !valid"
      role="alert"
      class="text-amber-800 dark:text-amber-200"
    >
      {{ label('BATCH_INVALID') }}
    </p>
    <div class="flex flex-wrap justify-end gap-2">
      <button
        type="button"
        :disabled="saving"
        class="rounded-lg px-3 py-2"
        @click="emit('cancel')"
      >
        {{ label('CANCEL') }}
      </button>
      <button
        v-if="confirming"
        type="button"
        :disabled="saving"
        class="rounded-lg px-3 py-2"
        @click="confirming = false"
      >
        {{ label('BATCH_BACK') }}
      </button>
      <button
        type="submit"
        :disabled="saving || !valid"
        class="rounded-lg bg-blue-700 px-4 py-2 font-semibold text-white disabled:opacity-50"
      >
        {{
          label(
            saving ? 'SAVING' : confirming ? 'BATCH_CONFIRM' : 'BATCH_REVIEW',
            { count: entries.length }
          )
        }}
      </button>
    </div>
  </form>
</template>
