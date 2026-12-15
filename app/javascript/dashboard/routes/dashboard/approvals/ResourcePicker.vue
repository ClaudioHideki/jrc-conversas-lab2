<script setup>
import { onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { approvalClient } from 'dashboard/api/approvals';
const props = defineProps({
  accountId: { type: [Number, String], required: true },
  resourceKey: { type: String, required: true },
  authority: { type: String, default: '' },
  modelValue: { type: [Number, String], default: '' },
});
const emit = defineEmits(['update:modelValue']);
const { t } = useI18n();
const rows = ref([]);
const page = ref(1);
const total = ref(0);
const error = ref(false);
const busy = ref(false);
let generation = 0;
watch(
  [() => props.accountId, () => props.resourceKey, () => props.authority],
  () => {
    generation += 1;
    page.value = 1;
    rows.value = [];
    total.value = 0;
    error.value = false;
    busy.value = false;
    emit('update:modelValue', '');
  },
  { flush: 'sync' }
);
watch(
  page,
  () => {
    generation += 1;
    rows.value = [];
    if (props.modelValue) emit('update:modelValue', '');
  },
  { flush: 'sync' }
);
onBeforeUnmount(() => {
  generation += 1;
});
watch(
  [() => props.accountId, () => props.resourceKey, page, () => props.authority],
  async ([account, key, number]) => {
    generation += 1;
    const current = generation;
    rows.value = [];
    total.value = 0;
    error.value = false;
    if (!key || key === 'crm.price_exception') return;
    busy.value = true;
    try {
      const result = await approvalClient(account).get('resources', {
        key,
        page: number,
        per_page: 25,
      });
      if (current === generation) {
        const count = Number(result.headers['x-total-count']);
        if (
          !Array.isArray(result.data) ||
          !Number.isSafeInteger(count) ||
          count < 0
        )
          throw new Error('Invalid authorized resource page');
        rows.value = result.data;
        total.value = count;
      }
    } catch {
      if (current === generation) error.value = true;
    } finally {
      if (current === generation) busy.value = false;
    }
  },
  { immediate: true }
);
</script>

<template>
  <div class="space-y-2">
    <label class="block text-sm"
      >{{ t('JRC_APPROVALS.resource')
      }}<select
        :value="modelValue"
        :disabled="busy"
        class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 p-2"
        @change="emit('update:modelValue', Number($event.target.value))"
      >
        <option value="">{{ t('JRC_APPROVALS.select') }}</option>
        <option
          v-for="row in rows"
          :key="row.id"
          :value="row.id"
        >
          #{{ row.id }} · {{ row.label }}
        </option>
      </select></label
    >
    <p
      v-if="busy"
      role="status"
    >
      {{ t('JRC_APPROVALS.loading') }}
    </p>
    <p
      v-if="error"
      role="alert"
    >
      {{ t('JRC_APPROVALS.loadError') }}
    </p>
    <p
      v-if="!busy && !error && !rows.length"
      class="text-xs"
    >
      {{ t('JRC_APPROVALS.empty') }}
    </p>
    <div
      v-if="!busy && !error"
      class="flex gap-2 text-xs"
    >
      <button
        type="button"
        :disabled="page <= 1"
        @click="page -= 1"
      >
        {{ t('JRC_APPROVALS.previous') }}</button
      ><span>{{ page }} · {{ total }}</span
      ><button
        type="button"
        :disabled="page * 25 >= total"
        @click="page += 1"
      >
        {{ t('JRC_APPROVALS.next') }}
      </button>
    </div>
  </div>
</template>
