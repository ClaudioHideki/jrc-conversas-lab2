<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { organizationStructureAPI } from 'dashboard/api/crm';
import teamsAPI from 'dashboard/api/teams';
import OrganizationOverview from './organization/OrganizationOverview.vue';
import OrganizationCompanies from './organization/OrganizationCompanies.vue';
import OrganizationUnits from './organization/OrganizationUnits.vue';
import OrganizationTeams from './organization/OrganizationTeams.vue';
import OrganizationCoverage from './organization/OrganizationCoverage.vue';
import { sameId } from './organization/organizationUi';

const { t } = useI18n();
const data = ref({
  group: {},
  operating_companies: [],
  business_units: [],
  teams: [],
  users: [],
  team_scopes: [],
  user_scopes: [],
  service_desk_units: [],
  legacy_user_scope_count: 0,
});
const loading = ref(false);
const loaded = ref(false);
const saving = ref(false);
const error = ref('');
const notice = ref('');
const activeSection = ref('overview');
const focus = ref({});
const sections = [
  { key: 'overview', icon: 'i-lucide-network' },
  { key: 'companies', icon: 'i-lucide-building-2' },
  { key: 'units', icon: 'i-lucide-layers' },
  { key: 'teams', icon: 'i-lucide-users-round' },
  { key: 'coverage', icon: 'i-lucide-target' },
];
const activeLabel = computed(() =>
  t(`CRM.ORGANIZATION_LAYOUT.NAV.${activeSection.value}`)
);
const navigate = destination => {
  activeSection.value = destination.section;
  focus.value = destination;
};
const message = exception =>
  []
    .concat(
      exception?.response?.data?.errors ||
        exception?.response?.data?.error ||
        exception?.message ||
        t('CRM.ORGANIZATION.ERROR')
    )
    .join(', ');
const load = async () => {
  loading.value = true;
  error.value = '';
  try {
    data.value = (await organizationStructureAPI.load()).data;
    loaded.value = true;
  } catch (exception) {
    error.value = message(exception);
  } finally {
    loading.value = false;
  }
};
const run = async (action, success = t('CRM.ORGANIZATION.SAVED')) => {
  if (saving.value) return false;
  saving.value = true;
  error.value = '';
  notice.value = '';
  try {
    data.value = (await action()).data;
    notice.value = success;
    return true;
  } catch (exception) {
    error.value = message(exception);
    return false;
  } finally {
    saving.value = false;
  }
};
const normalizeScope = form => {
  const payload = {
    ...form,
    team_id: form.team_id ? Number(form.team_id) : null,
    company_id: form.company_id ? Number(form.company_id) : null,
    business_unit_id: form.business_unit_id
      ? Number(form.business_unit_id)
      : null,
  };
  if (payload.scope === 'BUSINESS_UNIT') {
    const unit = data.value.business_units.find(item =>
      sameId(item.id, payload.business_unit_id)
    );
    payload.company_id = Number(unit?.company_id) || null;
  }
  if (payload.scope === 'GROUP') {
    payload.company_id = null;
    payload.business_unit_id = null;
  }
  if (payload.scope === 'COMPANY') payload.business_unit_id = null;
  if (form.user_id) payload.user_id = Number(form.user_id);
  return payload;
};
const actions = {
  saveSettings: settings =>
    run(() => organizationStructureAPI.updateSettings(settings)),
  saveCompany: (company, id = null, revision = null) =>
    run(() =>
      id
        ? organizationStructureAPI.updateCompany(id, company, revision)
        : organizationStructureAPI.createCompany(company)
    ),
  toggleCompany: company =>
    run(() =>
      organizationStructureAPI.updateCompany(
        company.id,
        {
          name: company.name,
          trade_name: company.trade_name,
          segment: company.segment,
          active: !company.active,
        },
        company.revision
      )
    ),
  saveUnit: (form, original = null) => {
    const settings = {
      ...(original?.settings || {}),
      ...(form.settings || {}),
    };
    if (form.service_desk_unit_id) {
      settings.service_desk_unit_id = String(form.service_desk_unit_id);
    } else {
      delete settings.service_desk_unit_id;
    }
    const payload = {
      company_id: Number(form.company_id),
      name: form.name,
      code: form.code,
      segment: form.segment,
      active: form.active,
      settings,
    };
    return run(() =>
      original
        ? organizationStructureAPI.updateBusinessUnit(original.id, payload)
        : organizationStructureAPI.createBusinessUnit(payload)
    );
  },
  toggleUnit: unit =>
    run(() =>
      organizationStructureAPI.updateBusinessUnit(unit.id, {
        company_id: unit.company_id,
        name: unit.name,
        code: unit.code,
        segment: unit.segment,
        active: !unit.active,
        settings: unit.settings || {},
      })
    ),
  deleteUnit: unit => {
    if (!window.confirm(t('CRM.ORGANIZATION.DELETE_UNIT', { name: unit.name })))
      return Promise.resolve(false);
    return run(() => organizationStructureAPI.deleteBusinessUnit(unit.id));
  },
  createTeam: form =>
    run(async () => {
      await teamsAPI.create({
        name: form.name,
        description: form.description,
        allow_auto_assign: false,
      });
      return organizationStructureAPI.load();
    }, t('CRM.ORGANIZATION.TEAM_CREATED')),
  addMember: (team, userId) =>
    run(async () => {
      const agentsList = [
        ...new Set([
          ...team.members.map(member => Number(member.id)),
          Number(userId),
        ]),
      ];
      await teamsAPI.updateAgents({ teamId: team.id, agentsList });
      return organizationStructureAPI.load();
    }),
  removeMember: (team, member) =>
    run(async () => {
      const agentsList = team.members
        .map(item => Number(item.id))
        .filter(id => id !== Number(member.id));
      await teamsAPI.updateAgents({ teamId: team.id, agentsList });
      return organizationStructureAPI.load();
    }),
  saveTeamScope: (form, id = null) =>
    run(() =>
      id
        ? organizationStructureAPI.updateTeamScope(id, normalizeScope(form))
        : organizationStructureAPI.createTeamScope(normalizeScope(form))
    ),
  saveUserScope: (form, id = null) =>
    run(() =>
      id
        ? organizationStructureAPI.updateUserScope(id, normalizeScope(form))
        : organizationStructureAPI.createUserScope(normalizeScope(form))
    ),
  deleteTeamScope: scope =>
    run(() => organizationStructureAPI.deleteTeamScope(scope.id)),
  deleteUserScope: scope =>
    run(() => organizationStructureAPI.deleteUserScope(scope.id)),
};

onMounted(load);
</script>

<template>
  <section class="min-w-0 space-y-4 text-n-slate-12">
    <header>
      <nav
        :aria-label="t('CRM.ORGANIZATION_LAYOUT.BREADCRUMB')"
        class="mb-3 flex flex-wrap items-center gap-2 text-xs text-n-slate-11"
      >
        <i aria-hidden="true" class="i-lucide-house size-3.5" />
        <span>{{ t('CRM.ORGANIZATION_LAYOUT.CRM') }}</span>
        <span aria-hidden="true">/</span>
        <span>{{ t('CRM.ORGANIZATION_LAYOUT.SETTINGS') }}</span>
        <span aria-hidden="true">/</span>
        <span>{{ t('CRM.ORGANIZATION_LAYOUT.TITLE') }}</span>
        <template v-if="activeSection !== 'overview'">
          <span aria-hidden="true">/</span>
          <span class="font-semibold text-n-slate-12">{{ activeLabel }}</span>
        </template>
      </nav>
      <div class="flex items-center gap-3">
        <span
          class="flex size-12 shrink-0 items-center justify-center rounded-2xl border border-n-blue-6 bg-n-blue-3 text-n-blue-11"
        >
          <i aria-hidden="true" class="i-lucide-network size-7" />
        </span>
        <div>
          <h2 class="text-xl font-bold tracking-tight">
            {{ t('CRM.ORGANIZATION_LAYOUT.TITLE') }}
          </h2>
          <p class="mt-0.5 text-sm text-n-slate-11">
            {{ t('CRM.ORGANIZATION_LAYOUT.SUBTITLE') }}
          </p>
        </div>
      </div>
    </header>
    <p
      v-if="error"
      role="alert"
      class="sticky top-0 z-10 rounded-lg border border-n-ruby-6 bg-n-ruby-3 p-3 text-sm text-n-ruby-11"
    >
      {{ error }}
      <button v-if="!loaded" type="button" class="ml-2 underline" @click="load">
        {{ t('CRM.WORKFLOW_UI.RETRY') }}
      </button>
    </p>
    <p
      v-if="notice"
      role="status"
      class="rounded-lg border border-n-teal-6 bg-n-teal-3 px-3 py-2 text-sm text-n-teal-11"
    >
      {{ notice }}
    </p>
    <p
      v-if="loading && !loaded"
      role="status"
      class="p-6 text-sm text-n-slate-11"
    >
      {{ t('CRM.HOMOLOGATION.LOADING') }}
    </p>
    <div
      v-if="loaded"
      class="grid min-w-0 gap-4 lg:grid-cols-[205px_minmax(0,1fr)]"
    >
      <nav
        :aria-label="t('CRM.ORGANIZATION_LAYOUT.TITLE')"
        class="flex gap-1 overflow-x-auto border-b border-n-weak pb-3 lg:flex-col lg:overflow-visible lg:border-b-0 lg:pt-3"
      >
        <button
          v-for="section in sections"
          :key="section.key"
          type="button"
          :aria-current="activeSection === section.key ? 'page' : undefined"
          class="flex shrink-0 items-center gap-3 rounded-lg border-l-4 px-3 py-3 text-left text-sm font-medium transition-colors"
          :class="
            activeSection === section.key
              ? 'border-n-brand bg-n-blue-3 font-semibold text-n-blue-11'
              : 'border-transparent text-n-slate-12 hover:bg-n-blue-2'
          "
          @click="navigate({ section: section.key })"
        >
          <i aria-hidden="true" class="size-5 shrink-0" :class="section.icon" />
          <span>{{ t(`CRM.ORGANIZATION_LAYOUT.NAV.${section.key}`) }}</span>
        </button>
      </nav>
      <div
        class="min-w-0 rounded-2xl border border-n-weak bg-n-solid-2 p-3 shadow-sm sm:p-4"
      >
        <OrganizationOverview
          v-show="activeSection === 'overview'"
          :data="data"
          :saving="saving"
          :actions="actions"
          @navigate="navigate"
        />
        <OrganizationCompanies
          v-show="activeSection === 'companies'"
          :data="data"
          :saving="saving"
          :actions="actions"
          :focus-id="focus.section === 'companies' ? focus.id : null"
          @navigate="navigate"
        />
        <OrganizationUnits
          v-show="activeSection === 'units'"
          :data="data"
          :saving="saving"
          :actions="actions"
          :focus-id="focus.section === 'units' ? focus.id : null"
          @navigate="navigate"
        />
        <OrganizationTeams
          v-show="activeSection === 'teams'"
          :data="data"
          :saving="saving"
          :actions="actions"
          :focus-id="focus.section === 'teams' ? focus.id : null"
          @navigate="navigate"
        />
        <OrganizationCoverage
          v-show="activeSection === 'coverage'"
          :data="data"
          :saving="saving"
          :actions="actions"
          :focus-id="focus.section === 'coverage' ? focus.id : null"
          @navigate="navigate"
        />
      </div>
    </div>
  </section>
</template>
