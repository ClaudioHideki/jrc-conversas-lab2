<script setup>
import { computed, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import OrganizationStatus from './OrganizationStatus.vue';
import OrganizationVisibility from './OrganizationVisibility.vue';
import { ui, sameId, scopeLabel } from './organizationUi';

const props = defineProps({
  data: { type: Object, required: true },
  saving: Boolean,
  actions: { type: Object, required: true },
  focusId: { type: [Number, String], default: null },
});
const emit = defineEmits(['navigate']);
const { t } = useI18n();
const tab = ref('teams');
const query = ref('');
const companyFilter = ref('');
const typeFilter = ref('');
const emptyScope = kind => ({
  team_id: '',
  ...(kind === 'users' ? { user_id: '' } : {}),
  scope: kind === 'users' ? 'COMPANY' : 'GROUP',
  company_id: '',
  business_unit_id: '',
  active: true,
});
const forms = reactive({
  teams: emptyScope('teams'),
  users: emptyScope('users'),
});
const editingIds = reactive({ teams: null, users: null });
const openEditors = reactive({ teams: false, users: false });
const form = computed(() => forms[tab.value]);
const scopeTypes = [
  { key: 'GROUP', label: 'CRM.ORGANIZATION.SCOPE_GROUP' },
  { key: 'COMPANY', label: 'CRM.ORGANIZATION_LAYOUT.COVERAGE.COMPANY_SCOPE' },
  {
    key: 'BUSINESS_UNIT',
    label: 'CRM.ORGANIZATION_LAYOUT.COVERAGE.UNIT_SCOPE',
  },
];
const allScopes = computed(() =>
  tab.value === 'teams' ? props.data.team_scopes : props.data.user_scopes
);
const filteredScopes = computed(() => {
  const term = query.value.trim().toLocaleLowerCase();
  return allScopes.value.filter(
    scope =>
      (!term ||
        [
          scope.team_name,
          scope.user_name,
          scope.company_name,
          scope.business_unit_name,
        ].some(value => value?.toLocaleLowerCase().includes(term))) &&
      (!companyFilter.value ||
        scope.scope === 'GROUP' ||
        sameId(scope.company_id, companyFilter.value)) &&
      (!typeFilter.value || scope.scope === typeFilter.value)
  );
});
const selectedTeam = computed(() =>
  props.data.teams.find(team => sameId(team.id, form.value.team_id))
);
const selectedUser = computed(() =>
  props.data.users.find(user => sameId(user.id, form.value.user_id))
);
const selectedCompany = computed(() =>
  props.data.operating_companies.find(company =>
    sameId(company.id, form.value.company_id)
  )
);
const selectedUnit = computed(() =>
  props.data.business_units.find(unit =>
    sameId(unit.id, form.value.business_unit_id)
  )
);
const userTeams = computed(() =>
  props.data.teams.filter(team =>
    team.members.some(member => sameId(member.id, forms.users.user_id))
  )
);
const unavailableUserTeam = computed(
  () =>
    tab.value === 'users' &&
    Boolean(forms.users.team_id) &&
    !userTeams.value.some(team => sameId(team.id, forms.users.team_id))
);
const exceptions = computed(() =>
  form.value.team_id
    ? props.data.user_scopes.filter(scope =>
        sameId(scope.team_id, form.value.team_id)
      )
    : props.data.user_scopes
);
const scopeName = computed(() =>
  scopeLabel(
    {
      ...form.value,
      company_name:
        form.value.scope === 'BUSINESS_UNIT'
          ? selectedUnit.value?.company_name
          : selectedCompany.value?.name,
      business_unit_name: selectedUnit.value?.name,
    },
    t
  )
);
const selectScope = (scope, kind = tab.value) => {
  tab.value = kind;
  editingIds[kind] = scope.id;
  Object.assign(forms[kind], emptyScope(kind), {
    team_id: scope.team_id || '',
    ...(kind === 'users' ? { user_id: scope.user_id } : {}),
    scope: scope.scope,
    company_id: scope.company_id || '',
    business_unit_id: scope.business_unit_id || '',
    active: scope.active,
  });
  openEditors[kind] = true;
};
const newScope = () => {
  editingIds[tab.value] = null;
  Object.assign(form.value, emptyScope(tab.value));
  openEditors[tab.value] = true;
};
const cancel = () => {
  const original = allScopes.value.find(scope =>
    sameId(scope.id, editingIds[tab.value])
  );
  if (original) selectScope(original);
  else openEditors[tab.value] = false;
};
const save = async () => {
  const kind = tab.value;
  const action =
    kind === 'teams'
      ? props.actions.saveTeamScope
      : props.actions.saveUserScope;
  const ok = await action({ ...form.value }, editingIds[kind]);
  if (ok) {
    openEditors[kind] = false;
    editingIds[kind] = null;
  }
};
const remove = async scope => {
  const kind = tab.value;
  const action =
    kind === 'teams'
      ? props.actions.deleteTeamScope
      : props.actions.deleteUserScope;
  if (await action(scope)) {
    if (sameId(scope.id, editingIds[kind])) {
      openEditors[kind] = false;
      editingIds[kind] = null;
    }
  }
};
const changeTab = kind => {
  tab.value = kind;
  if (!openEditors[kind]) {
    const first =
      kind === 'teams' ? props.data.team_scopes[0] : props.data.user_scopes[0];
    if (first) selectScope(first, kind);
  }
};
watch(
  () => props.focusId,
  id => {
    if (!id) return;
    tab.value = 'teams';
    const scope = props.data.team_scopes.find(item => sameId(item.team_id, id));
    if (scope) selectScope(scope, 'teams');
    else {
      newScope();
      forms.teams.team_id = id;
    }
  }
);
if (props.data.team_scopes.length) selectScope(props.data.team_scopes[0]);
</script>

<template>
  <div class="space-y-3">
    <header>
      <h3 class="text-lg font-bold">
        {{ t('CRM.ORGANIZATION_LAYOUT.NAV.coverage') }}
      </h3>
      <p class="mt-1 text-sm text-n-slate-11">
        {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.COVERAGE_HELP') }}
      </p>
    </header>
    <p :class="ui.note">
      <i
        aria-hidden="true"
        class="i-lucide-info mt-0.5 size-4 shrink-0 text-n-blue-11"
      />
      {{ t('CRM.ORGANIZATION_LAYOUT.PERMISSION_NOTE') }}
    </p>
    <div
      :class="ui.tabs"
      :aria-label="t('CRM.ORGANIZATION_LAYOUT.NAV.coverage')"
    >
      <button
        v-for="kind in ['teams', 'users']"
        :key="kind"
        type="button"
        :class="ui.tab(tab === kind)"
        :aria-pressed="tab === kind"
        @click="changeTab(kind)"
      >
        {{ t(`CRM.ORGANIZATION_LAYOUT.COVERAGE.TABS.${kind}`) }}
      </button>
    </div>
    <div class="flex flex-wrap items-end gap-3">
      <label class="relative min-w-[180px] flex-1">
        <span class="sr-only">
          {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.SEARCH') }}
        </span>
        <i
          aria-hidden="true"
          class="i-lucide-search pointer-events-none absolute left-3 top-2.5 size-4 text-n-slate-11"
        />
        <input
          v-model="query"
          type="search"
          :placeholder="t('CRM.ORGANIZATION_LAYOUT.COVERAGE.SEARCH')"
          :class="ui.input"
          class="pl-9"
        />
      </label>
      <label :class="ui.label" class="w-full sm:w-40">
        {{ t('CRM.ORGANIZATION.SCOPE_COMPANY') }}
        <select v-model="companyFilter" :class="ui.input">
          <option value="">{{ t('CRM.ORGANIZATION_LAYOUT.ALL') }}</option>
          <option
            v-for="company in data.operating_companies"
            :key="company.id"
            :value="company.id"
          >
            {{ company.name }}
          </option>
        </select>
      </label>
      <label :class="ui.label" class="w-full sm:w-40">
        {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.TYPE') }}
        <select v-model="typeFilter" :class="ui.input">
          <option value="">{{ t('CRM.ORGANIZATION_LAYOUT.ALL') }}</option>
          <option v-for="type in scopeTypes" :key="type.key" :value="type.key">
            {{ t(type.label) }}
          </option>
        </select>
      </label>
      <button
        type="button"
        :disabled="saving"
        :class="ui.primary"
        @click="newScope"
      >
        <i aria-hidden="true" class="i-lucide-plus size-4" />
        {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.ADD') }}
      </button>
    </div>
    <div :class="ui.tableWrap">
      <table :class="ui.table">
        <thead>
          <tr>
            <th :class="ui.th">
              {{
                t(
                  tab === 'teams'
                    ? 'CRM.ORGANIZATION_LAYOUT.COVERAGE.TEAM'
                    : 'CRM.ORGANIZATION_LAYOUT.COVERAGE.PERSON'
                )
              }}
            </th>
            <th :class="ui.th">
              {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.TYPE') }}
            </th>
            <th :class="ui.th">
              {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.LOCATIONS') }}
            </th>
            <th :class="ui.th">
              {{
                t(
                  tab === 'teams'
                    ? 'CRM.ORGANIZATION_LAYOUT.COVERAGE.MEMBERS'
                    : 'CRM.ORGANIZATION_LAYOUT.COVERAGE.TEAM'
                )
              }}
            </th>
            <th :class="ui.th">{{ t('CRM.ORGANIZATION.STATUS') }}</th>
            <th :class="ui.th">{{ t('CRM.ORGANIZATION.ACTIONS') }}</th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="scope in filteredScopes"
            :key="scope.id"
            :class="
              ui.row(sameId(scope.id, editingIds[tab]) && openEditors[tab])
            "
          >
            <td :class="ui.td">
              <button
                type="button"
                class="flex items-center gap-2 text-left font-semibold"
                :disabled="saving"
                @click="selectScope(scope)"
              >
                <i
                  aria-hidden="true"
                  class="size-4 shrink-0 text-n-blue-11"
                  :class="
                    tab === 'teams'
                      ? 'i-lucide-users-round'
                      : 'i-lucide-user-round'
                  "
                />
                {{ tab === 'teams' ? scope.team_name : scope.user_name }}
              </button>
            </td>
            <td :class="ui.td">
              <span
                class="whitespace-nowrap rounded-full px-2 py-0.5 text-xs font-medium"
                :class="
                  scope.scope === 'GROUP'
                    ? 'bg-n-slate-3 text-n-slate-12'
                    : scope.scope === 'COMPANY'
                      ? 'bg-n-blue-3 text-n-blue-11'
                      : 'bg-n-teal-3 text-n-teal-11'
                "
              >
                {{ t(scopeTypes.find(type => type.key === scope.scope).label) }}
              </span>
            </td>
            <td :class="ui.td">{{ scopeLabel(scope, t) }}</td>
            <td :class="ui.td">
              {{
                tab === 'teams'
                  ? (data.teams.find(team => sameId(team.id, scope.team_id))
                      ?.members_count ?? '—')
                  : scope.team_name || t('CRM.ORGANIZATION.DIRECT_SCOPE')
              }}
            </td>
            <td :class="ui.td">
              <OrganizationStatus :active="scope.active" />
            </td>
            <td :class="ui.td">
              <div class="flex items-center gap-1.5">
                <button
                  type="button"
                  :class="ui.secondary"
                  class="!min-h-7 !px-2 !py-1"
                  :disabled="saving"
                  :aria-label="
                    t('CRM.ORGANIZATION_LAYOUT.COVERAGE.EDIT_NAMED', {
                      name: scope.team_name || scope.user_name,
                    })
                  "
                  @click="selectScope(scope)"
                >
                  <i aria-hidden="true" class="i-lucide-pencil size-3.5" />
                </button>
                <button
                  type="button"
                  class="inline-flex size-7 items-center justify-center rounded-lg border border-n-weak text-n-ruby-11"
                  :disabled="saving"
                  :aria-label="
                    t('CRM.ORGANIZATION_LAYOUT.COVERAGE.DELETE_NAMED', {
                      name: scope.team_name || scope.user_name,
                    })
                  "
                  @click="remove(scope)"
                >
                  <i aria-hidden="true" class="i-lucide-trash-2 size-3.5" />
                </button>
              </div>
            </td>
          </tr>
          <tr v-if="!filteredScopes.length">
            <td colspan="6" class="p-6 text-center text-sm text-n-slate-11">
              {{
                t(
                  query || companyFilter || typeFilter
                    ? 'CRM.ORGANIZATION_LAYOUT.NO_RESULTS'
                    : 'CRM.ORGANIZATION_LAYOUT.COVERAGE.EMPTY'
                )
              }}
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <form v-if="openEditors[tab]" class="space-y-3" @submit.prevent="save">
      <div
        class="grid min-w-0 gap-3 xl:grid-cols-[minmax(0,1.7fr)_minmax(220px,1fr)]"
      >
        <section :class="ui.panel">
          <header :class="ui.panelHeader">
            <h4 class="flex items-center gap-2 text-sm font-bold">
              <i
                aria-hidden="true"
                class="i-lucide-pencil size-4 text-n-blue-11"
              />
              {{
                t(
                  editingIds[tab]
                    ? 'CRM.ORGANIZATION_LAYOUT.COVERAGE.EDIT'
                    : 'CRM.ORGANIZATION_LAYOUT.COVERAGE.ADD'
                )
              }}
              <span v-if="selectedTeam || selectedUser" class="font-medium">
                —
                {{ tab === 'teams' ? selectedTeam?.name : selectedUser?.name }}
              </span>
            </h4>
          </header>
          <fieldset :disabled="saving" class="space-y-3 p-3">
            <div class="grid gap-3 sm:grid-cols-2">
              <label v-if="tab === 'users'" :class="ui.label">
                {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.PERSON') }}
                <select v-model="form.user_id" required :class="ui.input">
                  <option value="">
                    {{ t('CRM.ORGANIZATION.SELECT_USER') }}
                  </option>
                  <option
                    v-for="user in data.users"
                    :key="user.id"
                    :value="user.id"
                  >
                    {{ user.name }}
                  </option>
                </select>
              </label>
              <label
                :class="[ui.label, tab === 'teams' ? 'sm:col-span-2' : '']"
              >
                {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.TEAM') }}
                <select
                  v-model="form.team_id"
                  :required="tab === 'teams'"
                  :class="ui.input"
                >
                  <option value="">
                    {{
                      t(
                        tab === 'teams'
                          ? 'CRM.ORGANIZATION.SELECT_DEPARTMENT'
                          : 'CRM.ORGANIZATION.DIRECT_SCOPE'
                      )
                    }}
                  </option>
                  <option
                    v-if="unavailableUserTeam"
                    :value="form.team_id"
                    disabled
                  >
                    {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.UNAVAILABLE_TEAM') }}
                  </option>
                  <option
                    v-for="team in tab === 'teams' ? data.teams : userTeams"
                    :key="team.id"
                    :value="team.id"
                  >
                    {{ team.name }}
                  </option>
                </select>
              </label>
            </div>
            <div
              class="grid gap-4 sm:grid-cols-[minmax(150px,0.8fr)_minmax(0,1.4fr)]"
            >
              <fieldset
                class="space-y-2.5 sm:border-r sm:border-n-weak sm:pr-3"
              >
                <legend class="sr-only">
                  {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.TYPE') }}
                </legend>
                <label
                  v-for="type in scopeTypes"
                  :key="type.key"
                  class="flex items-center gap-2 text-xs font-medium"
                >
                  <input
                    v-model="form.scope"
                    type="radio"
                    :name="`coverage-type-${tab}`"
                    :value="type.key"
                    class="size-4 accent-n-brand"
                  />
                  {{ t(type.label) }}
                </label>
              </fieldset>
              <div class="min-w-0 space-y-3">
                <label v-if="form.scope === 'COMPANY'" :class="ui.label">
                  {{ t('CRM.ORGANIZATION.SCOPE_COMPANY') }}
                  <select v-model="form.company_id" required :class="ui.input">
                    <option value="">
                      {{ t('CRM.ORGANIZATION.SELECT_COMPANY') }}
                    </option>
                    <option
                      v-for="company in data.operating_companies.filter(
                        item => item.active || sameId(item.id, form.company_id)
                      )"
                      :key="company.id"
                      :value="company.id"
                    >
                      {{ company.name }}
                    </option>
                  </select>
                </label>
                <label
                  v-else-if="form.scope === 'BUSINESS_UNIT'"
                  :class="ui.label"
                >
                  {{ t('CRM.ORGANIZATION.SCOPE_UNIT') }}
                  <select
                    v-model="form.business_unit_id"
                    required
                    :class="ui.input"
                  >
                    <option value="">
                      {{ t('CRM.ORGANIZATION.SELECT_UNIT') }}
                    </option>
                    <option
                      v-for="unit in data.business_units.filter(
                        item =>
                          item.company_id &&
                          (item.active ||
                            sameId(item.id, form.business_unit_id))
                      )"
                      :key="unit.id"
                      :value="unit.id"
                    >
                      {{ unit.company_name }} · {{ unit.name }}
                    </option>
                  </select>
                </label>
                <div
                  v-else
                  class="rounded-lg border border-n-weak bg-n-blue-2 p-3 text-xs text-n-slate-11"
                >
                  {{ t('CRM.ORGANIZATION.ALL_COMPANIES') }}
                </div>
                <p
                  v-if="form.scope === 'COMPANY'"
                  class="text-xs text-n-slate-11"
                >
                  {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.COMPANY_UNITS') }}
                </p>
                <label class="flex items-center gap-2 text-xs font-medium">
                  <input
                    v-model="form.active"
                    type="checkbox"
                    class="size-4 accent-n-brand"
                  />
                  {{ t('CRM.ORGANIZATION.ACTIVE') }}
                </label>
              </div>
            </div>
            <p :class="ui.note">
              <i
                aria-hidden="true"
                class="i-lucide-info mt-0.5 size-3.5 shrink-0"
              />
              {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.LINK_NOTE') }}
            </p>
          </fieldset>
        </section>
        <aside :class="ui.panel">
          <header :class="ui.panelHeader">
            <h4 class="flex items-center gap-2 text-sm font-bold">
              <i
                aria-hidden="true"
                class="i-lucide-target size-4 text-n-blue-11"
              />
              {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.SUMMARY') }}
            </h4>
          </header>
          <dl class="space-y-3 p-4 text-sm">
            <div class="flex items-start gap-2">
              <i
                aria-hidden="true"
                class="i-lucide-users-round mt-0.5 size-4 shrink-0 text-n-blue-11"
              />
              <div>
                <dt class="text-xs text-n-slate-11">
                  {{
                    t(
                      tab === 'teams'
                        ? 'CRM.ORGANIZATION_LAYOUT.COVERAGE.TEAM'
                        : 'CRM.ORGANIZATION_LAYOUT.COVERAGE.PERSON'
                    )
                  }}
                </dt>
                <dd class="break-words font-semibold">
                  {{
                    (tab === 'teams'
                      ? selectedTeam?.name
                      : selectedUser?.name) || '—'
                  }}
                </dd>
              </div>
            </div>
            <div v-if="selectedTeam" class="flex items-center gap-2">
              <i
                aria-hidden="true"
                class="i-lucide-user-round size-4 shrink-0 text-n-blue-11"
              />
              <dt>{{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.MEMBERS') }}</dt>
              <dd class="font-semibold">{{ selectedTeam.members_count }}</dd>
            </div>
            <div class="flex items-start gap-2">
              <i
                aria-hidden="true"
                class="i-lucide-building-2 mt-0.5 size-4 shrink-0 text-n-blue-11"
              />
              <div>
                <dt class="text-xs text-n-slate-11">
                  {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.LOCATIONS') }}
                </dt>
                <dd class="break-words font-medium">{{ scopeName || '—' }}</dd>
              </div>
            </div>
            <div class="flex items-center gap-2">
              <dt>{{ t('CRM.ORGANIZATION.STATUS') }}</dt>
              <dd><OrganizationStatus :active="form.active" /></dd>
            </div>
          </dl>
          <button
            v-if="selectedTeam"
            type="button"
            class="mx-4 mb-4 flex items-center gap-1.5 border-t border-n-weak pt-3 text-left text-xs font-semibold text-n-blue-11"
            @click="emit('navigate', { section: 'teams', id: selectedTeam.id })"
          >
            <i
              aria-hidden="true"
              class="i-lucide-arrow-up-right size-4 shrink-0"
            />
            {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.VIEW_MEMBERS') }}
          </button>
        </aside>
      </div>
      <p v-if="tab === 'users'" :class="ui.note">
        <i aria-hidden="true" class="i-lucide-info mt-0.5 size-4 shrink-0" />
        {{ t('CRM.ORGANIZATION.USER_COVERAGE_HELP') }}
      </p>
      <div class="flex flex-wrap justify-end gap-2">
        <button
          type="button"
          :disabled="saving"
          :class="ui.secondary"
          @click="cancel"
        >
          {{ t('CRM.CANCEL') }}
        </button>
        <button
          type="submit"
          :disabled="saving || unavailableUserTeam"
          :class="ui.primary"
        >
          {{ t('CRM.ORGANIZATION_LAYOUT.SAVE_CHANGES') }}
        </button>
      </div>
    </form>
    <details v-if="tab === 'teams'" :class="ui.panel">
      <summary class="cursor-pointer px-4 py-3 text-sm font-semibold">
        {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.EXCEPTIONS') }}
        <span
          class="ml-2 rounded-full bg-n-blue-3 px-2 py-0.5 text-xs text-n-blue-11"
        >
          {{ exceptions.length }}
        </span>
      </summary>
      <div class="space-y-3 border-t border-n-weak p-3">
        <p class="text-xs text-n-slate-11">
          {{ t('CRM.ORGANIZATION.USER_COVERAGE_HELP') }}
        </p>
        <button
          v-for="scope in exceptions"
          :key="scope.id"
          type="button"
          class="flex w-full flex-wrap items-center justify-between gap-2 rounded-lg border border-n-weak p-2 text-left text-xs hover:bg-n-blue-2"
          @click="selectScope(scope, 'users')"
        >
          <strong>{{ scope.user_name }}</strong>
          <span>{{ scopeLabel(scope, t) }}</span>
          <OrganizationStatus :active="scope.active" />
        </button>
        <button type="button" :class="ui.secondary" @click="changeTab('users')">
          {{ t('CRM.ORGANIZATION_LAYOUT.COVERAGE.MANAGE_USERS') }}
        </button>
      </div>
    </details>
    <OrganizationVisibility
      :group="data.group"
      :saving="saving"
      :actions="actions"
    />
    <p
      v-if="data.legacy_user_scope_count"
      class="rounded-lg border border-n-amber-6 bg-n-amber-2 p-3 text-xs text-n-amber-11"
    >
      {{
        t('CRM.ORGANIZATION.LEGACY_SCOPES', {
          count: data.legacy_user_scope_count,
        })
      }}
    </p>
  </div>
</template>
