<script setup>
import { computed, getCurrentInstance, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import { useServiceDesk } from '../composables/useServiceDesk';
import { canRead } from '../helpers/access';
const props = defineProps({
  modelValue: { type: String, default: '' },
  label: { type: String, required: true },
  resource: { type: String, required: true },
  unitId: { type: String, default: '' },
  disabled: { type: Boolean, default: false },
  compact: Boolean,
  collapsibleSearch: Boolean,
  currentName: { type: String, default: '' },
  currentPhone: { type: String, default: '' },
  teamId: { type: String, default: '' },
  queueId: { type: String, default: '' },
  valueKey: {
    type: String,
    default: 'id',
    validator: value => ['id', 'membership_id'].includes(value),
  },
  parentId: { type: String, default: '' },
  rootsOnly: Boolean,
  allowedIds: { type: Array, default: () => [] },
  companyId: { type: [String, Number], default: null },
  contactId: { type: String, default: '' },
  emptyText: { type: String, default: '' },
  refreshKey: { type: Number, default: 0 },
});
const emit = defineEmits(['update:modelValue', 'selected']);
const { t } = useI18n();
const session = useServiceDesk();
const { uid } = getCurrentInstance();
const key = `lookup:${uid}`;
const searchId = `lookup-search-${uid}`;
const searchOpen = ref(false);
const search = ref('');
const page = ref(1);
let timer;
const result = computed(() => session.resource(key));
const allowed = computed(
  () =>
    !props.disabled &&
    !!props.unitId &&
    session.state.status === 'ready' &&
    canRead(session.state.context, props.resource)
);
const showSearch = computed(
  () =>
    allowed.value &&
    (!props.compact ||
      result.value.meta?.total > 20 ||
      search.value ||
      searchOpen.value)
);
const availableItems = computed(() =>
  result.value.items.filter(
    item =>
      (!props.rootsOnly || !item.parent_id) &&
      (!props.parentId || item.parent_id === props.parentId) &&
      item[props.valueKey] &&
      (!props.allowedIds.length || props.allowedIds.includes(item.id)) &&
      (!props.companyId || item.company_id === String(props.companyId)) &&
      (!props.contactId ||
        !item.contact_id ||
        item.contact_id === props.contactId)
  )
);
const options = computed(() => {
  const values = availableItems.value.map(item => ({
    value: item[props.valueKey],
    label:
      props.resource === 'requesters'
        ? [item.name, item.email || item.phone_number]
            .filter(Boolean)
            .join(' — ')
        : item.name,
  }));
  if (
    props.modelValue &&
    props.currentName &&
    !values.some(item => item.value === props.modelValue)
  )
    values.unshift({ value: props.modelValue, label: props.currentName });
  return [{ value: '', label: t('JRC_SERVICE_DESK.COMMON.select') }, ...values];
});
const selectedPhone = computed(() =>
  props.resource === 'requesters' &&
  session.state.status === 'ready' &&
  canRead(session.state.context, 'requesters') &&
  session.state.context.units.some(unit => unit.id === props.unitId)
    ? availableItems.value.find(item => item.id === props.modelValue)
        ?.phone_number ||
      (props.modelValue && props.currentName ? props.currentPhone : '')
    : null
);
const choose = value => {
  if (!allowed.value) return;
  const id = String(value || '');
  const row = availableItems.value.find(item => item[props.valueKey] === id);
  if (id && !row && id !== props.modelValue) return;
  emit('update:modelValue', id);
  emit('selected', row ? { ...row } : null);
};
const load = () => {
  if (!allowed.value) {
    session.resetResource(key);
    return;
  }
  session.load(key, props.resource, {
    unit_id: props.unitId,
    q: search.value,
    page: page.value,
    per_page: 20,
    ...(props.resource === 'requesters' && props.companyId
      ? { company_id: props.companyId }
      : {}),
    ...(props.resource === 'assignees' && props.teamId
      ? { team_id: props.teamId }
      : {}),
    ...(props.resource === 'assignees' && props.queueId
      ? { queue_id: props.queueId }
      : {}),
  });
};
watch(
  [
    allowed,
    () => props.unitId,
    () => props.resource,
    () => props.teamId,
    () => props.queueId,
    () => props.companyId,
    () => props.refreshKey,
  ],
  () => {
    clearTimeout(timer);
    searchOpen.value = false;
    page.value = 1;
    search.value = '';
    session.resetResource(key);
    load();
  },
  { immediate: true }
);
watch(search, () => {
  clearTimeout(timer);
  session.resetResource(key);
  page.value = 1;
  timer = setTimeout(load, 300);
});
watch(page, load);
onBeforeUnmount(() => {
  clearTimeout(timer);
  session.resetResource(key);
});
</script>

<template>
  <div class="sd-lookup" :class="collapsibleSearch && 'relative'">
    <label class="sd-label">
      <span>
        {{ label }}
      </span>
      <Select
        :model-value="modelValue"
        :options="options"
        :disabled="!allowed || result.status === 'loading'"
        @update:model-value="choose"
      />
    </label>
    <button
      v-if="collapsibleSearch && showSearch"
      type="button"
      :aria-controls="searchOpen ? searchId : undefined"
      :aria-expanded="searchOpen"
      :aria-label="`${label}: ${t('JRC_SERVICE_DESK.COMMON.search_options')}`"
      :title="t('JRC_SERVICE_DESK.COMMON.search_options')"
      class="absolute end-0 top-0 flex min-h-5 items-center gap-1 rounded px-1 text-xs text-n-blue-11 hover:bg-n-blue-3 focus-visible:ring-2 focus-visible:ring-n-blue-9"
      @click="searchOpen = !searchOpen"
    >
      <span class="i-lucide-search size-3 shrink-0" aria-hidden="true" />
      {{ t('JRC_SERVICE_DESK.COMMON.search') }}
    </button>
    <p
      v-if="selectedPhone"
      class="m-0 flex items-center gap-2 text-sm text-n-slate-11"
    >
      <span class="i-lucide-phone size-4" aria-hidden="true" />
      <span>{{ selectedPhone }}</span>
    </p>
    <div
      v-if="!collapsibleSearch || (searchOpen && allowed)"
      :id="collapsibleSearch ? searchId : undefined"
      :class="
        collapsibleSearch
          ? 'absolute inset-x-0 top-full z-30 mt-1 grid min-w-44 gap-2 rounded-lg border border-n-strong bg-n-solid-1 p-2 shadow-lg'
          : 'contents'
      "
    >
      <Input
        v-if="showSearch"
        v-model="search"
        size="sm"
        :autofocus="collapsibleSearch"
        :aria-label="`${label}: ${t('JRC_SERVICE_DESK.COMMON.search_options')}`"
        :placeholder="t('JRC_SERVICE_DESK.COMMON.search_options')"
        maxlength="200"
        @keydown.enter="collapsibleSearch && $event.preventDefault()"
      />
      <div
        v-if="result.meta && result.meta.total > 20"
        class="flex items-center justify-between gap-1"
      >
        <Button
          size="xs"
          variant="ghost"
          :label="t('JRC_SERVICE_DESK.COMMON.previous')"
          :disabled="page === 1"
          @click="page -= 1"
        />
        <span class="text-xs text-n-slate-11">
          {{
            t('JRC_SERVICE_DESK.COMMON.option_page', {
              page,
              pages: Math.ceil(result.meta.total / 20),
            })
          }}
        </span>
        <Button
          size="xs"
          variant="ghost"
          :label="t('JRC_SERVICE_DESK.COMMON.next')"
          :disabled="page * 20 >= result.meta.total"
          @click="page += 1"
        />
      </div>
    </div>
    <p v-if="!allowed" class="m-0 text-xs text-n-slate-11">
      {{ t('JRC_SERVICE_DESK.OPS.lookup_disabled') }}
    </p>
    <p
      v-else-if="
        ['empty', 'pending', 'error', 'invalid_contract'].includes(
          result.status
        )
      "
      class="m-0 text-xs text-n-slate-11"
    >
      {{
        result.status === 'empty' && !search && emptyText
          ? emptyText
          : t(`JRC_SERVICE_DESK.STATES.${result.status}`)
      }}
    </p>
  </div>
</template>
