<script setup>
import { computed, ref, watch } from 'vue';
import { useStore } from 'vuex';
import { useI18n } from 'vue-i18n';
import leadFieldsAPI from 'dashboard/api/crm/leadFields';
import { authorityScope } from 'dashboard/store/crm/authorityScope';

const props = defineProps({
  accountId: { type: [Number, String], required: true },
  canEdit: Boolean,
});
const { t } = useI18n();
const store = useStore();
const scope = computed(() =>
  [props.accountId, authorityScope(store.getters)].join(':')
);
const saved = ref([]);
const fields = ref([]);
const loading = ref(false);
const saving = ref(false);
const loaded = ref(false);
const message = ref('');
const error = ref('');
let nextId = 0;
let generation = 0;
const row = name => {
  nextId += 1;
  return { id: nextId, name };
};
const reset = () => {
  fields.value = saved.value.map(row);
  error.value = '';
  message.value = '';
};
const load = async () => {
  generation += 1;
  const request = generation;
  const identity = scope.value;
  loaded.value = false;
  loading.value = true;
  saving.value = false;
  saved.value = [];
  reset();
  try {
    const { data } = await leadFieldsAPI.get(props.accountId);
    if (request !== generation || identity !== scope.value) return;
    saved.value = data.fields;
    reset();
    loaded.value = true;
  } catch {
    if (request === generation && identity === scope.value)
      error.value = 'LOAD_ERROR';
  } finally {
    if (request === generation && identity === scope.value)
      loading.value = false;
  }
};
watch(scope, load, { immediate: true });

const names = computed(() => fields.value.map(({ name }) => name.trim()));
const changed = computed(
  () => JSON.stringify(names.value) !== JSON.stringify(saved.value)
);
const valid = computed(
  () =>
    names.value.every(Boolean) &&
    new Set(names.value.map(name => name.toLowerCase())).size ===
      names.value.length
);
const save = async () => {
  if (
    !props.canEdit ||
    !loaded.value ||
    saving.value ||
    !changed.value ||
    !valid.value
  )
    return;
  const request = generation;
  const identity = scope.value;
  saving.value = true;
  error.value = '';
  message.value = '';
  try {
    const { data } = await leadFieldsAPI.update(props.accountId, names.value);
    if (request !== generation || identity !== scope.value) return;
    saved.value = data.fields;
    reset();
    message.value = 'SAVED';
  } catch {
    if (request === generation && identity === scope.value)
      error.value = 'SAVE_ERROR';
  } finally {
    if (request === generation && identity === scope.value)
      saving.value = false;
  }
};
</script>

<template>
  <form class="space-y-3" @submit.prevent="save">
    <header>
      <h4 class="font-semibold">{{ t('CRM.LEAD_FIELD_SETTINGS.TITLE') }}</h4>
      <p class="text-sm text-n-slate-11">
        {{ t('CRM.LEAD_FIELD_SETTINGS.NOTE') }}
      </p>
    </header>
    <p v-if="loading" role="status" class="text-sm text-n-slate-11">
      {{ t('CRM.AGENDA_RECORD.LOADING') }}
    </p>
    <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t(`CRM.LEAD_FIELD_SETTINGS.${error}`) }}
      <button
        v-if="error === 'LOAD_ERROR'"
        type="button"
        class="underline"
        @click="load"
      >
        {{ t('CRM.ACTIVITY_EDIT.RETRY') }}
      </button>
    </p>
    <p v-if="message" role="status" class="text-sm text-n-teal-11">
      {{ t(`CRM.LEAD_FIELD_SETTINGS.${message}`) }}
    </p>
    <template v-if="loaded">
      <p v-if="!fields.length" class="text-sm text-n-slate-11">
        {{ t('CRM.LEAD_FIELD_SETTINGS.EMPTY') }}
      </p>
      <div
        v-for="(field, index) in fields"
        :key="field.id"
        class="flex items-center gap-2"
      >
        <input
          v-if="canEdit"
          v-model="field.name"
          :aria-label="t('CRM.SALES_FLOW.FIELD_LABEL')"
          :placeholder="t('CRM.SALES_FLOW.FIELD_LABEL')"
          :disabled="saving"
          maxlength="80"
          required
          class="w-full max-w-md rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2 text-sm"
        />
        <span v-else class="text-sm">{{ field.name }}</span>
        <button
          v-if="canEdit"
          type="button"
          :disabled="saving"
          :aria-label="t('CRM.SALES_FLOW.REMOVE_FIELD')"
          class="rounded-lg p-2 text-n-ruby-11"
          @click="fields.splice(index, 1)"
        >
          <i class="i-lucide-trash-2 size-4" aria-hidden="true" />
        </button>
      </div>
      <div v-if="canEdit" class="flex flex-wrap items-center gap-3 text-sm">
        <button
          type="button"
          :disabled="saving || fields.length >= 30"
          class="font-semibold text-n-blue-11 disabled:opacity-50"
          @click="fields.push(row(''))"
        >
          {{ t('CRM.SALES_FLOW.ADD_FIELD') }}
        </button>
        <button
          v-if="changed"
          type="button"
          :disabled="saving"
          class="text-n-slate-11 disabled:opacity-50"
          @click="reset"
        >
          {{ t('CRM.LEAD_FIELD_SETTINGS.CANCEL') }}
        </button>
        <button
          type="submit"
          :disabled="saving || !changed || !valid"
          class="rounded-lg bg-n-brand px-3 py-2 font-semibold text-white disabled:opacity-50"
        >
          {{ t('CRM.LEAD_FIELD_SETTINGS.SAVE') }}
        </button>
      </div>
    </template>
  </form>
</template>
