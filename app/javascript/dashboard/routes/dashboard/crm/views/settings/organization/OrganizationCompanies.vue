<script setup>
import { computed, reactive, ref, watch } from 'vue';
import { RouterLink, useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import CorporateProfileFields from '../CorporateProfileFields.vue';
import OrganizationStatus from './OrganizationStatus.vue';
import { ui, sameId, companyUnits, companyTeams } from './organizationUi';

const props = defineProps({
  data: { type: Object, required: true },
  saving: Boolean,
  actions: { type: Object, required: true },
  focusId: { type: [Number, String], default: null },
});
const emit = defineEmits(['navigate']);
const { t } = useI18n();
const route = useRoute();
const tr = (key, values = {}) =>
  t(`CRM.ORGANIZATION_LAYOUT.COMPANY.${key}`, values);
const companies = computed(() => props.data.operating_companies || []);
const users = computed(() => props.data.users || []);
const query = ref('');
const status = ref('all');
const selectedId = ref(null);
const revision = ref(null);
const creating = ref(false);
const expanded = ref(true);
const tab = ref('general');
const emptyForm = () => ({
  name: '',
  trade_name: '',
  segment: '',
  active: true,
  owner_id: null,
  tax_id: '',
  state_registration: '',
  municipal_registration: '',
  profile: {},
});
const form = reactive(emptyForm());
const selectedCompany = computed(() =>
  companies.value.find(company => sameId(company.id, selectedId.value))
);
const filteredCompanies = computed(() => {
  const search = query.value.trim().toLocaleLowerCase();
  return companies.value.filter(company => {
    const matchesStatus =
      status.value === 'all' ||
      (status.value === 'active' ? company.active : !company.active);
    const matchesQuery = [company.name, company.trade_name, company.segment]
      .filter(Boolean)
      .some(value => String(value).toLocaleLowerCase().includes(search));
    return matchesStatus && matchesQuery;
  });
});
const relatedUnits = computed(() => companyUnits(props.data, selectedId.value));
const relatedTeams = computed(() => companyTeams(props.data, selectedId.value));
const corporateRoute = computed(() => ({
  name: 'jrc_customer_company',
  params: { accountId: route.params.accountId, companyId: selectedId.value },
}));
const fiscalAddress = computed(() =>
  selectedCompany.value?.fiscal_addresses?.find(address =>
    sameId(address.id, selectedCompany.value.profile?.fiscal_address_id)
  )
);

const selectCompany = company => {
  selectedId.value = company.id;
  revision.value = company.revision;
  creating.value = false;
  expanded.value = true;
  tab.value = 'general';
  Object.assign(form, emptyForm(), {
    name: company.name || '',
    trade_name: company.trade_name || '',
    segment: company.segment || '',
    active: company.active !== false,
    owner_id: company.owner_id ?? null,
    tax_id: company.tax_id || '',
    state_registration: company.state_registration || '',
    municipal_registration: company.municipal_registration || '',
    profile: JSON.parse(JSON.stringify(company.profile || {})),
  });
};
const addCompany = () => {
  creating.value = true;
  selectedId.value = null;
  revision.value = null;
  expanded.value = true;
  tab.value = 'general';
  Object.assign(form, emptyForm());
};
const cancel = () => {
  if (selectedCompany.value) selectCompany(selectedCompany.value);
  else {
    creating.value = false;
    Object.assign(form, emptyForm());
  }
  expanded.value = false;
};
const save = async () => {
  const previousIds = new Set(companies.value.map(company => company.id));
  const wasCreating = creating.value;
  const saved = await props.actions.saveCompany(
    {
      ...form,
      profile: JSON.parse(JSON.stringify(form.profile)),
    },
    wasCreating ? null : selectedId.value,
    revision.value
  );
  if (!saved) return;
  const record = wasCreating
    ? companies.value.find(company => !previousIds.has(company.id))
    : selectedCompany.value;
  if (record) selectCompany(record);
};
const toggleStatus = async company => {
  await props.actions.toggleCompany(company);
  if (sameId(selectedId.value, company.id) && selectedCompany.value) {
    form.active = selectedCompany.value.active;
    revision.value = selectedCompany.value.revision;
  }
};

watch(
  companies,
  records => {
    if (creating.value) return;
    if (!selectedCompany.value && records.length) {
      selectCompany(
        records.find(company => sameId(company.id, props.focusId)) || records[0]
      );
    } else if (!records.length) {
      selectedId.value = null;
    }
  },
  { immediate: true }
);
watch(
  () => props.focusId,
  id => {
    if (id === 'new') {
      addCompany();
      return;
    }
    const company = companies.value.find(record => sameId(record.id, id));
    if (company) selectCompany(company);
  },
  { immediate: true }
);
</script>

<template>
  <section
    class="min-w-0 space-y-4"
    aria-labelledby="organization-companies-title"
  >
    <header class="flex flex-wrap items-center justify-between gap-3">
      <h3
        id="organization-companies-title"
        class="text-lg font-semibold text-n-slate-12"
      >
        {{ tr('TITLE') }}
      </h3>
      <button
        type="button"
        :class="ui.primary"
        :disabled="saving"
        @click="addCompany"
      >
        <span class="i-lucide-plus size-4" aria-hidden="true" />
        {{ tr('ADD') }}
      </button>
    </header>

    <div class="flex flex-wrap items-center gap-4">
      <label class="relative min-w-48 flex-1">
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
        class="flex min-w-48 items-center gap-3 text-sm font-medium text-n-slate-12"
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
      <table :class="ui.table" class="min-w-[650px]">
        <thead>
          <tr>
            <th :class="ui.th">{{ tr('COMPANY') }}</th>
            <th :class="ui.th">{{ t('CRM.ORGANIZATION.SEGMENT') }}</th>
            <th :class="ui.th" class="text-center">
              {{ tr('UNITS') }}
            </th>
            <th :class="ui.th">{{ t('CRM.ORGANIZATION.STATUS') }}</th>
            <th :class="ui.th" class="text-right">
              {{ t('CRM.ORGANIZATION.ACTIONS') }}
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="company in filteredCompanies"
            :key="company.id"
            :class="ui.row(sameId(company.id, selectedId))"
          >
            <td :class="ui.td">
              <button
                type="button"
                class="flex items-center gap-2 text-left font-semibold text-n-slate-12"
                :disabled="saving"
                @click="selectCompany(company)"
              >
                <span
                  class="i-lucide-building-2 size-4 shrink-0 text-n-blue-10"
                  aria-hidden="true"
                />
                {{ company.name }}
              </button>
            </td>
            <td :class="ui.td">{{ company.segment || tr('NOT_INFORMED') }}</td>
            <td :class="ui.td" class="text-center tabular-nums">
              {{ companyUnits(data, company.id).length }}
            </td>
            <td :class="ui.td">
              <OrganizationStatus :active="company.active" />
            </td>
            <td :class="ui.td">
              <div class="flex justify-end gap-2">
                <button
                  type="button"
                  class="!min-h-7 !px-2.5 !py-1 text-xs"
                  :class="[ui.secondary]"
                  :disabled="saving"
                  :aria-label="tr('EDIT_NAME', { name: company.name })"
                  @click="selectCompany(company)"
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
                    company.active
                      ? t('CRM.ORGANIZATION.DEACTIVATE')
                      : t('CRM.ORGANIZATION.ACTIVATE')
                  "
                  :aria-label="
                    tr(company.active ? 'DEACTIVATE_NAME' : 'ACTIVATE_NAME', {
                      name: company.name,
                    })
                  "
                  @click="toggleStatus(company)"
                >
                  <span class="i-lucide-power size-3.5" aria-hidden="true" />
                </button>
              </div>
            </td>
          </tr>
          <tr v-if="!filteredCompanies.length">
            <td
              colspan="5"
              class="px-4 py-10 text-center text-sm text-n-slate-11"
            >
              {{ companies.length ? tr('NO_RESULTS') : tr('EMPTY') }}
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <form
      v-if="selectedCompany || creating"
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
            <span class="i-lucide-building-2 size-6" aria-hidden="true" />
          </span>
          <div class="min-w-0">
            <h4 class="font-semibold text-n-slate-12">
              {{
                creating
                  ? tr('NEW')
                  : tr('DETAIL_TITLE', { name: selectedCompany.name })
              }}
            </h4>
            <RouterLink
              v-if="selectedCompany"
              :to="corporateRoute"
              class="mt-0.5 inline-flex items-center gap-1 text-xs font-medium text-n-blue-11 hover:underline"
            >
              <span
                class="i-lucide-external-link size-3.5"
                aria-hidden="true"
              />
              {{ tr('OPEN_CORPORATE') }}
            </RouterLink>
          </div>
        </div>
        <button
          type="button"
          :class="ui.secondary"
          :aria-expanded="expanded"
          aria-controls="organization-company-editor"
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
        id="organization-company-editor"
        class="space-y-4 p-4"
      >
        <div :class="ui.tabs" role="tablist" :aria-label="tr('DETAIL_TABS')">
          <button
            id="organization-company-general-tab"
            type="button"
            role="tab"
            :aria-selected="tab === 'general'"
            aria-controls="organization-company-general"
            :class="ui.tab(tab === 'general')"
            class="inline-flex items-center gap-2"
            @click="tab = 'general'"
          >
            <span class="i-lucide-building-2 size-4" aria-hidden="true" />
            {{ tr('GENERAL') }}
          </button>
          <button
            id="organization-company-units-tab"
            type="button"
            role="tab"
            :disabled="creating"
            :aria-selected="tab === 'units'"
            aria-controls="organization-company-units"
            :class="ui.tab(tab === 'units')"
            class="inline-flex items-center gap-2 disabled:opacity-50"
            @click="tab = 'units'"
          >
            <span class="i-lucide-layers size-4" aria-hidden="true" />
            {{ tr('UNITS') }}
          </button>
          <button
            id="organization-company-teams-tab"
            type="button"
            role="tab"
            :disabled="creating"
            :aria-selected="tab === 'teams'"
            aria-controls="organization-company-teams"
            :class="ui.tab(tab === 'teams')"
            class="inline-flex items-center gap-2 disabled:opacity-50"
            @click="tab = 'teams'"
          >
            <span class="i-lucide-users-round size-4" aria-hidden="true" />
            {{ tr('TEAMS') }}
          </button>
        </div>

        <div
          v-show="tab === 'general'"
          id="organization-company-general"
          role="tabpanel"
          aria-labelledby="organization-company-general-tab"
          class="space-y-4"
        >
          <fieldset
            :disabled="saving"
            class="grid min-w-0 gap-x-6 gap-y-3 md:grid-cols-2"
          >
            <label :class="ui.label">
              <span>
                {{ tr('DISPLAY_NAME') }}
                <span class="text-n-ruby-9">*</span>
              </span>
              <input v-model="form.name" required :class="ui.input" />
            </label>
            <label :class="ui.label">
              {{ t('CRM.ORGANIZATION.SEGMENT') }}
              <input v-model="form.segment" :class="ui.input" />
            </label>
            <div :class="ui.label">
              <span>{{ tr('CORPORATE_RECORD') }}</span>
              <div
                class="flex min-h-9 items-center rounded-lg border border-n-weak bg-n-slate-2 px-3 text-sm font-normal text-n-slate-11"
              >
                {{ selectedCompany?.name || tr('NEW_CORPORATE_RECORD') }}
              </div>
            </div>
            <label :class="ui.label">
              {{ t('CRM.CORPORATE.OWNER') }}
              <select v-model="form.owner_id" :class="ui.input">
                <option :value="null">
                  {{ t('CRM.ORGANIZATION.SELECT_USER') }}
                </option>
                <option v-for="user in users" :key="user.id" :value="user.id">
                  {{ user.name }}
                </option>
              </select>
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
            <label :class="ui.label">
              {{ t('CRM.ORGANIZATION.TRADE_NAME') }}
              <input v-model="form.trade_name" :class="ui.input" />
            </label>
          </fieldset>

          <section
            class="overflow-hidden rounded-xl border border-n-weak"
            :aria-label="tr('FISCAL')"
          >
            <header
              class="flex flex-wrap items-center justify-between gap-2 bg-n-blue-2 px-3 py-2"
            >
              <div
                class="flex items-center gap-2 text-sm font-semibold text-n-slate-12"
              >
                <span
                  class="i-lucide-file-text size-4 text-n-blue-10"
                  aria-hidden="true"
                />
                {{ tr('FISCAL') }}
                <span
                  class="rounded-full border border-n-weak px-2 py-0.5 text-[10px] font-medium text-n-slate-11"
                >
                  {{ tr('SHARED_DATA') }}
                </span>
              </div>
              <RouterLink
                v-if="selectedCompany"
                :to="corporateRoute"
                class="inline-flex items-center gap-1 text-xs font-medium text-n-blue-11 hover:underline"
              >
                <span
                  class="i-lucide-external-link size-3.5"
                  aria-hidden="true"
                />
                {{ tr('VIEW_CORPORATE') }}
              </RouterLink>
            </header>
            <dl class="grid gap-3 p-3 sm:grid-cols-3">
              <div>
                <dt class="mb-1 text-xs font-medium text-n-slate-11">
                  {{ t('CRM.CORPORATE.legal_name') }}
                </dt>
                <dd
                  class="min-h-8 rounded-md bg-n-slate-3 px-2 py-1.5 text-xs text-n-slate-12"
                >
                  {{
                    selectedCompany?.profile?.legal_name || tr('NOT_INFORMED')
                  }}
                </dd>
              </div>
              <div>
                <dt class="mb-1 text-xs font-medium text-n-slate-11">
                  {{ t('CRM.CORPORATE.tax_id') }}
                </dt>
                <dd
                  class="min-h-8 rounded-md bg-n-slate-3 px-2 py-1.5 text-xs text-n-slate-12"
                >
                  {{ selectedCompany?.tax_id || tr('NOT_INFORMED') }}
                </dd>
              </div>
              <div>
                <dt class="mb-1 text-xs font-medium text-n-slate-11">
                  {{ t('CRM.CORPORATE.fiscal_address_id') }}
                </dt>
                <dd
                  class="min-h-8 rounded-md bg-n-slate-3 px-2 py-1.5 text-xs text-n-slate-12"
                >
                  {{ fiscalAddress?.label || tr('ADDRESS_PENDING') }}
                </dd>
              </div>
            </dl>
            <p class="flex items-start gap-2 px-3 pb-3 text-xs text-n-slate-11">
              <span
                class="i-lucide-info mt-0.5 size-3.5 shrink-0"
                aria-hidden="true"
              />
              {{ tr('FISCAL_NOTE') }}
            </p>
          </section>

          <details class="rounded-xl border border-n-weak">
            <summary
              class="cursor-pointer px-3 py-2.5 text-sm font-medium text-n-blue-11"
            >
              {{ tr('CORPORATE_EDITOR') }}
            </summary>
            <div class="space-y-3 border-t border-n-weak p-3">
              <fieldset :disabled="saving" class="grid gap-3 sm:grid-cols-3">
                <label
                  v-for="field in [
                    'tax_id',
                    'state_registration',
                    'municipal_registration',
                  ]"
                  :key="field"
                  :class="ui.label"
                >
                  {{ t(`CRM.CORPORATE.${field}`) }}
                  <input v-model="form[field]" :class="ui.input" />
                </label>
              </fieldset>
              <CorporateProfileFields
                v-model="form.profile"
                :users="users"
                :addresses="selectedCompany?.fiscal_addresses || []"
                :disabled="saving"
              />
            </div>
          </details>
        </div>

        <div
          v-if="tab === 'units'"
          id="organization-company-units"
          role="tabpanel"
          aria-labelledby="organization-company-units-tab"
        >
          <div
            v-if="relatedUnits.length"
            class="divide-y divide-n-weak rounded-xl border border-n-weak"
          >
            <div
              v-for="unit in relatedUnits"
              :key="unit.id"
              class="flex flex-wrap items-center justify-between gap-3 p-3"
            >
              <div class="flex items-center gap-2">
                <span
                  class="i-lucide-layers size-4 text-n-blue-10"
                  aria-hidden="true"
                />
                <div>
                  <p class="text-sm font-medium text-n-slate-12">
                    {{ unit.name }}
                  </p>
                  <p class="text-xs text-n-slate-11">{{ unit.code }}</p>
                </div>
              </div>
              <div class="flex items-center gap-3">
                <OrganizationStatus :active="unit.active" />
                <button
                  type="button"
                  :class="ui.secondary"
                  :disabled="saving"
                  @click="emit('navigate', { section: 'units', id: unit.id })"
                >
                  {{ tr('MANAGE') }}
                  <span
                    class="i-lucide-arrow-up-right size-3.5"
                    aria-hidden="true"
                  />
                </button>
              </div>
            </div>
          </div>
          <p
            v-else
            class="rounded-xl border border-dashed border-n-weak p-6 text-center text-sm text-n-slate-11"
          >
            {{ tr('NO_UNITS') }}
          </p>
        </div>

        <div
          v-if="tab === 'teams'"
          id="organization-company-teams"
          role="tabpanel"
          aria-labelledby="organization-company-teams-tab"
        >
          <div
            v-if="relatedTeams.length"
            class="divide-y divide-n-weak rounded-xl border border-n-weak"
          >
            <div
              v-for="team in relatedTeams"
              :key="team.id"
              class="flex flex-wrap items-center justify-between gap-3 p-3"
            >
              <div class="flex items-center gap-2">
                <span
                  class="i-lucide-users-round size-4 text-n-blue-10"
                  aria-hidden="true"
                />
                <span class="text-sm font-medium text-n-slate-12">
                  {{ team.name }}
                </span>
              </div>
              <div class="flex items-center gap-3">
                <span class="text-xs text-n-slate-11">
                  {{ team.members_count }} {{ t('CRM.ORGANIZATION.MEMBERS') }}
                </span>
                <button
                  type="button"
                  :class="ui.secondary"
                  :disabled="saving"
                  @click="emit('navigate', { section: 'teams', id: team.id })"
                >
                  {{ tr('MANAGE') }}
                  <span
                    class="i-lucide-arrow-up-right size-3.5"
                    aria-hidden="true"
                  />
                </button>
              </div>
            </div>
          </div>
          <p
            v-else
            class="rounded-xl border border-dashed border-n-weak p-6 text-center text-sm text-n-slate-11"
          >
            {{ tr('NO_TEAMS') }}
          </p>
        </div>

        <div
          :class="ui.note"
          class="flex flex-wrap items-center justify-between gap-2"
        >
          <p class="flex min-w-0 flex-1 items-start gap-2">
            <span
              class="i-lucide-info mt-0.5 size-4 shrink-0"
              aria-hidden="true"
            />
            {{ tr('STRUCTURE_NOTE') }}
          </p>
          <button
            type="button"
            class="inline-flex items-center gap-1 whitespace-nowrap font-semibold text-n-blue-11 hover:underline"
            :disabled="saving"
            @click="emit('navigate', { section: 'coverage' })"
          >
            <span class="i-lucide-external-link size-3.5" aria-hidden="true" />
            {{ tr('MANAGE_COVERAGE') }}
          </button>
        </div>
        <footer
          v-if="tab === 'general'"
          class="flex justify-end gap-2 border-t border-n-weak pt-3"
        >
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
