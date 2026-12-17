<script setup>
import { computed, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import OrganizationStatus from './OrganizationStatus.vue';
import { ui, sameId, unitTeams } from './organizationUi';

const props = defineProps({
  data: { type: Object, required: true },
  saving: Boolean,
  actions: { type: Object, required: true },
  focusId: { type: [Number, String], default: null },
});
const emit = defineEmits(['navigate']);
const { t } = useI18n();
const tr = (key, values = {}) =>
  t(`CRM.ORGANIZATION_LAYOUT.UNIT.${key}`, values);
const units = computed(() => props.data.business_units || []);
const companies = computed(() => props.data.operating_companies || []);
const serviceDeskUnits = computed(() => props.data.service_desk_units || []);
const query = ref('');
const companyFilter = ref('');
const status = ref('all');
const selectedId = ref(null);
const originalUnit = ref(null);
const creating = ref(false);
const expanded = ref(true);
const emptyForm = () => ({
  company_id: '',
  name: '',
  code: '',
  segment: '',
  active: true,
  service_desk_unit_id: '',
});
const form = reactive(emptyForm());
const selectedUnit = computed(() =>
  units.value.find(unit => sameId(unit.id, selectedId.value))
);
const availableCompanies = computed(() =>
  companies.value.filter(
    company => company.active || sameId(company.id, form.company_id)
  )
);
const filteredUnits = computed(() => {
  const search = query.value.trim().toLocaleLowerCase();
  return units.value.filter(unit => {
    const matchesCompany =
      !companyFilter.value || sameId(unit.company_id, companyFilter.value);
    const matchesStatus =
      status.value === 'all' ||
      (status.value === 'active' ? unit.active : !unit.active);
    const matchesQuery = [unit.name, unit.code, unit.company_name]
      .filter(Boolean)
      .some(value => String(value).toLocaleLowerCase().includes(search));
    return matchesCompany && matchesStatus && matchesQuery;
  });
});
const relatedTeams = computed(() => unitTeams(props.data, selectedId.value));
const unavailableServiceDeskLink = computed(
  () =>
    form.service_desk_unit_id &&
    !serviceDeskUnits.value.some(unit =>
      sameId(unit.id, form.service_desk_unit_id)
    )
);
const serviceDeskLabel = unit => {
  const linkedId = unit.settings?.service_desk_unit_id;
  if (!linkedId) return tr('NOT_LINKED');
  return (
    serviceDeskUnits.value.find(record => sameId(record.id, linkedId))?.name ||
    tr('UNAVAILABLE_LINK')
  );
};

const selectUnit = unit => {
  selectedId.value = unit.id;
  originalUnit.value = JSON.parse(JSON.stringify(unit));
  creating.value = false;
  expanded.value = true;
  Object.assign(form, emptyForm(), {
    company_id: unit.company_id || '',
    name: unit.name || '',
    code: unit.code || '',
    segment: unit.segment || '',
    active: unit.active !== false,
    service_desk_unit_id: unit.settings?.service_desk_unit_id
      ? String(unit.settings.service_desk_unit_id)
      : '',
  });
};
const addUnit = () => {
  creating.value = true;
  selectedId.value = null;
  originalUnit.value = null;
  expanded.value = true;
  Object.assign(form, emptyForm());
};
const cancel = () => {
  if (selectedUnit.value) selectUnit(selectedUnit.value);
  else {
    creating.value = false;
    originalUnit.value = null;
    Object.assign(form, emptyForm());
  }
  expanded.value = false;
};
const save = async () => {
  const previousIds = new Set(units.value.map(unit => unit.id));
  const wasCreating = creating.value;
  const saved = await props.actions.saveUnit(
    { ...form, company_id: Number(form.company_id) },
    originalUnit.value
  );
  if (!saved) return;
  const record = wasCreating
    ? units.value.find(unit => !previousIds.has(unit.id))
    : selectedUnit.value;
  if (record) selectUnit(record);
};
const toggleStatus = async unit => {
  await props.actions.toggleUnit(unit);
  if (sameId(selectedId.value, unit.id) && selectedUnit.value) {
    form.active = selectedUnit.value.active;
  }
};
const removeUnit = async unit => {
  const removed = await props.actions.deleteUnit(unit);
  if (!removed || !sameId(selectedId.value, unit.id)) return;
  if (units.value.length) selectUnit(units.value[0]);
  else {
    selectedId.value = null;
    originalUnit.value = null;
    creating.value = false;
  }
};

watch(
  units,
  records => {
    if (creating.value) return;
    if (!selectedUnit.value && records.length) {
      selectUnit(
        records.find(unit => sameId(unit.id, props.focusId)) || records[0]
      );
    } else if (!records.length) {
      selectedId.value = null;
      originalUnit.value = null;
    }
  },
  { immediate: true }
);
watch(
  () => props.focusId,
  id => {
    if (id === 'new') {
      addUnit();
      return;
    }
    const unit = units.value.find(record => sameId(record.id, id));
    if (unit) selectUnit(unit);
  },
  { immediate: true }
);
</script>

<template>
  <section class="min-w-0 space-y-4" aria-labelledby="organization-units-title">
    <header class="flex flex-wrap items-center justify-between gap-3">
      <h3
        id="organization-units-title"
        class="text-lg font-semibold text-n-slate-12"
      >
        {{ tr('TITLE') }}
      </h3>
      <button
        type="button"
        :class="ui.primary"
        :disabled="saving"
        @click="addUnit"
      >
        <span class="i-lucide-plus size-4" aria-hidden="true" />
        {{ tr('ADD') }}
      </button>
    </header>

    <div class="flex flex-wrap items-center gap-4">
      <label class="min-w-48 flex-1">
        <span class="sr-only">{{ tr('COMPANY_FILTER') }}</span>
        <select v-model="companyFilter" :class="ui.input">
          <option value="">{{ tr('ALL_COMPANIES') }}</option>
          <option
            v-for="company in companies"
            :key="company.id"
            :value="company.id"
          >
            {{ company.name }}
          </option>
        </select>
      </label>
      <label class="relative min-w-48 flex-[1.5]">
        <span class="sr-only">{{ tr('SEARCH') }}</span>
        <span
          class="i-lucide-search pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-n-slate-10"
          aria-hidden="true"
        />
        <input
          v-model="query"
          type="search"
          :class="ui.input"
          class="!pl-9"
          :placeholder="tr('SEARCH')"
        />
      </label>
      <label
        class="flex min-w-44 items-center gap-3 text-sm font-medium text-n-slate-12"
      >
        <span>{{ t('CRM.ORGANIZATION.STATUS') }}</span>
        <select v-model="status" :class="ui.input">
          <option value="all">{{ tr('ALL_STATUSES') }}</option>
          <option value="active">{{ tr('ACTIVE_FILTER') }}</option>
          <option value="inactive">{{ tr('INACTIVE_FILTER') }}</option>
        </select>
      </label>
    </div>

    <div :class="ui.tableWrap">
      <table :class="ui.table" class="min-w-[780px]">
        <thead>
          <tr>
            <th :class="ui.th">{{ tr('UNIT') }}</th>
            <th :class="ui.th">{{ t('CRM.ORGANIZATION.CODE') }}</th>
            <th :class="ui.th">{{ tr('COMPANY') }}</th>
            <th :class="ui.th">{{ tr('SERVICE_DESK_LINK') }}</th>
            <th :class="ui.th">{{ t('CRM.ORGANIZATION.STATUS') }}</th>
            <th :class="ui.th" class="text-right">
              {{ t('CRM.ORGANIZATION.ACTIONS') }}
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="unit in filteredUnits"
            :key="unit.id"
            :class="ui.row(sameId(unit.id, selectedId))"
          >
            <td :class="ui.td">
              <button
                type="button"
                class="flex items-center gap-2 text-left font-semibold text-n-slate-12"
                :disabled="saving"
                @click="selectUnit(unit)"
              >
                <span
                  class="i-lucide-layers size-4 shrink-0 text-n-blue-10"
                  aria-hidden="true"
                />
                {{ unit.name }}
              </button>
            </td>
            <td :class="ui.td" class="whitespace-nowrap">
              {{ unit.code }}
            </td>
            <td :class="ui.td">
              {{ unit.company_name || t('CRM.ORGANIZATION.LEGACY_UNASSIGNED') }}
            </td>
            <td :class="ui.td">
              <span
                class="inline-flex rounded-full bg-n-slate-3 px-2 py-0.5 text-xs text-n-slate-11"
              >
                {{ serviceDeskLabel(unit) }}
              </span>
            </td>
            <td :class="ui.td"><OrganizationStatus :active="unit.active" /></td>
            <td :class="ui.td">
              <div class="flex justify-end gap-2">
                <button
                  type="button"
                  class="!min-h-7 !px-2.5 !py-1 text-xs"
                  :class="[ui.secondary]"
                  :disabled="saving"
                  :aria-label="tr('EDIT_NAME', { name: unit.name })"
                  @click="selectUnit(unit)"
                >
                  <span class="i-lucide-pencil size-3.5" aria-hidden="true" />
                  {{ tr('EDIT') }}
                </button>
                <button
                  type="button"
                  class="!min-h-7 !px-2.5 !py-1 text-xs"
                  :class="[ui.secondary]"
                  :disabled="saving"
                  :title="
                    unit.active
                      ? t('CRM.ORGANIZATION.DEACTIVATE')
                      : t('CRM.ORGANIZATION.ACTIVATE')
                  "
                  :aria-label="
                    tr(unit.active ? 'DEACTIVATE_NAME' : 'ACTIVATE_NAME', {
                      name: unit.name,
                    })
                  "
                  @click="toggleStatus(unit)"
                >
                  <span class="i-lucide-power size-3.5" aria-hidden="true" />
                </button>
                <button
                  type="button"
                  :class="[ui.secondary]"
                  class="text-n-ruby-11 !min-h-7 !px-2.5 !py-1 text-xs"
                  :disabled="saving"
                  :title="t('CRM.ORGANIZATION.DELETE')"
                  :aria-label="tr('DELETE_NAME', { name: unit.name })"
                  @click="removeUnit(unit)"
                >
                  <span class="i-lucide-trash-2 size-3.5" aria-hidden="true" />
                </button>
              </div>
            </td>
          </tr>
          <tr v-if="!filteredUnits.length">
            <td
              colspan="6"
              class="px-4 py-10 text-center text-sm text-n-slate-11"
            >
              {{ units.length ? tr('NO_RESULTS') : tr('EMPTY') }}
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <form
      v-if="selectedUnit || creating"
      :class="ui.panel"
      @submit.prevent="save"
    >
      <header
        :class="ui.panelHeader"
        class="flex flex-wrap items-center justify-between gap-3"
      >
        <div class="flex min-w-0 items-center gap-3">
          <span
            class="flex size-10 shrink-0 items-center justify-center rounded-xl bg-n-blue-3 text-n-blue-10"
          >
            <span class="i-lucide-layers size-6" aria-hidden="true" />
          </span>
          <h4 class="font-semibold text-n-slate-12">
            {{
              creating
                ? tr('NEW')
                : tr('DETAIL_TITLE', { name: selectedUnit.name })
            }}
          </h4>
        </div>
        <button
          type="button"
          :class="ui.secondary"
          :aria-expanded="expanded"
          aria-controls="organization-unit-editor"
          @click="expanded = !expanded"
        >
          <span
            :class="expanded ? 'i-lucide-chevron-up' : 'i-lucide-chevron-down'"
            class="size-3.5"
            aria-hidden="true"
          />
          {{ expanded ? tr('COLLAPSE') : tr('EXPAND') }}
        </button>
      </header>

      <div
        v-show="expanded"
        id="organization-unit-editor"
        class="space-y-4 p-4"
      >
        <fieldset
          :disabled="saving"
          class="grid min-w-0 gap-x-6 gap-y-3 md:grid-cols-2"
        >
          <label :class="ui.label">
            <span>
              {{ tr('COMPANY') }}
              <span class="text-n-ruby-9">*</span>
            </span>
            <select v-model="form.company_id" required :class="ui.input">
              <option value="">
                {{ t('CRM.ORGANIZATION.SELECT_COMPANY') }}
              </option>
              <option
                v-for="company in availableCompanies"
                :key="company.id"
                :value="company.id"
              >
                {{ company.name }}
              </option>
            </select>
          </label>
          <label :class="ui.label">
            {{ t('CRM.ORGANIZATION.SEGMENT') }}
            <input v-model="form.segment" :class="ui.input" />
          </label>
          <label :class="ui.label">
            <span>
              {{ t('CRM.ORGANIZATION.UNIT_NAME') }}
              <span class="text-n-ruby-9">*</span>
            </span>
            <input v-model="form.name" required :class="ui.input" />
          </label>
          <label :class="ui.label">
            <span>
              {{ t('CRM.ORGANIZATION.CODE') }}
              <span class="text-n-ruby-9">*</span>
            </span>
            <input v-model="form.code" required :class="ui.input" />
          </label>
          <label :class="ui.label">
            <span>{{ t('CRM.ORGANIZATION.STATUS') }}</span>
            <span class="flex min-h-9 items-center gap-2 font-normal">
              <input
                v-model="form.active"
                type="checkbox"
                class="size-4 accent-current"
              />
              {{ tr('ACTIVE') }}
            </span>
          </label>
        </fieldset>

        <section
          class="overflow-hidden rounded-xl border border-n-weak"
          :aria-label="tr('INTEGRATION')"
        >
          <header
            class="flex items-center gap-2 bg-n-blue-2 px-3 py-2 text-sm font-semibold text-n-slate-12"
          >
            <span
              class="i-lucide-plug size-4 text-n-blue-10"
              aria-hidden="true"
            />
            {{ tr('INTEGRATION') }}
          </header>
          <div class="grid items-center gap-4 p-3 md:grid-cols-2">
            <label :class="ui.label">
              {{ tr('LINKED_UNIT') }}
              <select
                v-model="form.service_desk_unit_id"
                :class="ui.input"
                :disabled="saving"
              >
                <option value="">{{ tr('NOT_LINKED') }}</option>
                <option
                  v-if="unavailableServiceDeskLink"
                  :value="form.service_desk_unit_id"
                >
                  {{ tr('UNAVAILABLE_LINK') }}
                </option>
                <option
                  v-for="unit in serviceDeskUnits"
                  :key="unit.id"
                  :value="String(unit.id)"
                >
                  {{ unit.name }}
                </option>
              </select>
            </label>
            <p
              class="flex items-start gap-2 text-xs text-n-slate-11 md:border-l md:border-n-weak md:pl-4"
            >
              <span
                class="i-lucide-info mt-0.5 size-4 shrink-0"
                aria-hidden="true"
              />
              {{ tr('INTEGRATION_NOTE') }}
            </p>
          </div>
        </section>

        <section
          class="overflow-hidden rounded-xl border border-n-weak"
          :aria-label="tr('TEAMS')"
        >
          <header
            class="flex flex-wrap items-center justify-between gap-2 bg-n-blue-2 px-3 py-2"
          >
            <h5
              class="flex items-center gap-2 text-sm font-semibold text-n-slate-12"
            >
              <span
                class="i-lucide-users-round size-4 text-n-blue-10"
                aria-hidden="true"
              />
              {{ tr('TEAMS') }}
            </h5>
            <button
              type="button"
              class="inline-flex items-center gap-1 text-xs font-medium text-n-blue-11 hover:underline"
              :disabled="saving"
              @click="emit('navigate', { section: 'coverage' })"
            >
              <span
                class="i-lucide-external-link size-3.5"
                aria-hidden="true"
              />
              {{ tr('MANAGE_COVERAGE') }}
            </button>
          </header>
          <div class="space-y-3 p-3">
            <div
              v-if="!creating && relatedTeams.length"
              class="flex flex-wrap gap-2"
            >
              <button
                v-for="team in relatedTeams"
                :key="team.id"
                type="button"
                :class="ui.secondary"
                :disabled="saving"
                @click="emit('navigate', { section: 'teams', id: team.id })"
              >
                <span
                  class="i-lucide-users-round size-3.5"
                  aria-hidden="true"
                />
                {{ team.name }}
                <span
                  class="i-lucide-arrow-up-right size-3"
                  aria-hidden="true"
                />
              </button>
            </div>
            <p v-else class="text-sm text-n-slate-11">
              {{ creating ? tr('CREATE_BEFORE_COVERAGE') : tr('NO_TEAMS') }}
            </p>
            <p class="flex items-start gap-2 text-xs text-n-slate-11">
              <span
                class="i-lucide-info mt-0.5 size-3.5 shrink-0"
                aria-hidden="true"
              />
              {{ tr('TEAMS_NOTE') }}
            </p>
          </div>
        </section>

        <footer class="flex justify-end gap-2 border-t border-n-weak pt-3">
          <button
            type="button"
            :class="ui.secondary"
            :disabled="saving"
            @click="cancel"
          >
            {{ tr('CANCEL') }}
          </button>
          <button type="submit" :class="ui.primary" :disabled="saving">
            {{ creating ? tr('ADD') : tr('SAVE') }}
          </button>
        </footer>
      </div>
    </form>
  </section>
</template>
