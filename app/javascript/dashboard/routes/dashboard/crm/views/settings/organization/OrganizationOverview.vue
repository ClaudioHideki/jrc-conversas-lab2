<script setup>
import { computed, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import CorporateProfileFields from '../CorporateProfileFields.vue';
import OrganizationStatus from './OrganizationStatus.vue';
import OrganizationVisibility from './OrganizationVisibility.vue';
import { ui, companyUnits, companyTeams, initials } from './organizationUi';

const props = defineProps({
  data: { type: Object, required: true },
  saving: Boolean,
  actions: { type: Object, required: true },
});
const emit = defineEmits(['navigate']);
const { t } = useI18n();
const editing = ref(false);
const groupForm = reactive({ group_name: '', approval_authorities: {} });
const metrics = computed(() => [
  {
    key: 'COMPANIES',
    value: props.data.operating_companies.length,
    icon: 'i-lucide-building-2',
  },
  {
    key: 'UNITS',
    value: props.data.business_units.length,
    icon: 'i-lucide-layers',
  },
  {
    key: 'TEAMS',
    value: props.data.teams.length,
    icon: 'i-lucide-users-round',
  },
  {
    key: 'PEOPLE',
    value: props.data.users.length,
    icon: 'i-lucide-user-round',
  },
]);
const editGroup = () => {
  groupForm.group_name = props.data.group.name || '';
  groupForm.approval_authorities = JSON.parse(
    JSON.stringify(props.data.group.approval_authorities || {})
  );
  editing.value = true;
};
const saveGroup = async () => {
  if (
    await props.actions.saveSettings({
      ...groupForm,
      scope_enforcement_enabled:
        props.data.group.scope_enforcement_enabled === true,
    })
  )
    editing.value = false;
};
</script>

<template>
  <div class="space-y-4">
    <section :class="ui.panel">
      <div class="flex flex-wrap items-center justify-between gap-3 px-4 py-3">
        <div class="flex min-w-0 items-center gap-3">
          <span
            class="flex size-10 shrink-0 items-center justify-center rounded-xl bg-n-blue-3 text-n-blue-11"
          >
            <i aria-hidden="true" class="i-lucide-users-round size-6" />
          </span>
          <div class="min-w-0">
            <h3 class="break-words text-lg font-bold">{{ data.group.name }}</h3>
            <p class="mt-0.5 flex items-center gap-1.5 text-xs text-n-slate-11">
              <i aria-hidden="true" class="i-lucide-link size-3.5" />
              {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.ACCOUNT') }}
            </p>
          </div>
        </div>
        <button
          type="button"
          :disabled="saving"
          :class="ui.secondary"
          @click="editGroup"
        >
          <i aria-hidden="true" class="i-lucide-pencil size-4" />
          {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.EDIT') }}
        </button>
      </div>
      <div
        class="grid grid-cols-2 gap-2 border-t border-n-weak p-3 xl:grid-cols-4"
      >
        <div
          v-for="metric in metrics"
          :key="metric.key"
          class="flex items-center gap-3 rounded-xl bg-n-blue-2 px-3 py-2.5"
        >
          <span
            class="flex size-9 shrink-0 items-center justify-center rounded-lg bg-n-blue-3 text-n-blue-11"
          >
            <i aria-hidden="true" class="size-5" :class="metric.icon" />
          </span>
          <div class="min-w-0">
            <p class="text-xs text-n-slate-11">
              {{ t(`CRM.ORGANIZATION_LAYOUT.OVERVIEW.METRICS.${metric.key}`) }}
            </p>
            <p class="text-2xl font-bold leading-tight tabular-nums">
              {{ metric.value }}
            </p>
          </div>
        </div>
      </div>
      <p class="px-4 pb-3 text-xs text-n-slate-11">
        {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.COUNTS_NOTE') }}
      </p>
      <form
        v-if="editing"
        class="space-y-3 border-t border-n-weak p-4"
        @submit.prevent="saveGroup"
      >
        <label :class="ui.label">
          {{ t('CRM.ORGANIZATION.GROUP') }}
          <input
            v-model="groupForm.group_name"
            required
            :disabled="saving"
            :class="ui.input"
          />
        </label>
        <details class="rounded-lg border border-n-weak p-3">
          <summary class="cursor-pointer text-sm font-medium">
            {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.AUTHORITIES') }}
          </summary>
          <CorporateProfileFields
            v-model="groupForm.approval_authorities"
            class="mt-3"
            :users="data.users"
            :disabled="saving"
            authority-only
          />
        </details>
        <div class="flex flex-wrap justify-end gap-2">
          <button
            type="button"
            :disabled="saving"
            :class="ui.secondary"
            @click="editing = false"
          >
            {{ t('CRM.CANCEL') }}
          </button>
          <button type="submit" :disabled="saving" :class="ui.primary">
            {{ t('CRM.ORGANIZATION_LAYOUT.SAVE_CHANGES') }}
          </button>
        </div>
      </form>
    </section>

    <section class="space-y-2">
      <header class="flex flex-wrap items-center justify-between gap-2 px-1">
        <h3 class="text-base font-bold">
          {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.COMPANIES') }}
        </h3>
        <button
          type="button"
          :class="ui.primary"
          :disabled="saving"
          @click="emit('navigate', { section: 'companies', id: 'new' })"
        >
          <i aria-hidden="true" class="i-lucide-plus size-4" />
          {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.ADD_COMPANY') }}
        </button>
      </header>
      <div :class="ui.tableWrap">
        <table :class="ui.table">
          <thead>
            <tr>
              <th :class="ui.th">{{ t('CRM.ORGANIZATION.SCOPE_COMPANY') }}</th>
              <th :class="ui.th">{{ t('CRM.ORGANIZATION.SEGMENT') }}</th>
              <th :class="ui.th">
                {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.METRICS.UNITS') }}
              </th>
              <th :class="ui.th">
                {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.METRICS.TEAMS') }}
              </th>
              <th :class="ui.th">{{ t('CRM.ORGANIZATION.STATUS') }}</th>
              <th :class="ui.th">{{ t('CRM.ORGANIZATION.ACTIONS') }}</th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="company in data.operating_companies"
              :key="company.id"
              :class="ui.row(false)"
            >
              <td :class="ui.td">
                <button
                  type="button"
                  class="flex items-center gap-2 text-left font-semibold"
                  @click="
                    emit('navigate', { section: 'companies', id: company.id })
                  "
                >
                  <i
                    aria-hidden="true"
                    class="i-lucide-building-2 size-4 shrink-0 text-n-blue-11"
                  />
                  {{ company.name }}
                </button>
              </td>
              <td :class="ui.td">{{ company.segment || '—' }}</td>
              <td :class="ui.td">
                {{ companyUnits(data, company.id).length }}
              </td>
              <td :class="ui.td">
                {{ companyTeams(data, company.id).length }}
              </td>
              <td :class="ui.td">
                <OrganizationStatus :active="company.active" />
              </td>
              <td :class="ui.td">
                <button
                  type="button"
                  class="!min-h-7 !px-2.5 !py-1 text-xs"
                  :class="[ui.secondary]"
                  @click="
                    emit('navigate', { section: 'companies', id: company.id })
                  "
                >
                  <i aria-hidden="true" class="i-lucide-list-filter size-3.5" />
                  {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.MANAGE') }}
                </button>
              </td>
            </tr>
            <tr v-if="!data.operating_companies.length">
              <td colspan="6" class="p-6 text-center text-sm text-n-slate-11">
                {{ t('CRM.ORGANIZATION_LAYOUT.EMPTY') }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </section>

    <div class="grid min-w-0 gap-3 xl:grid-cols-2">
      <section :class="ui.panel">
        <header :class="ui.panelHeader">
          <h3 class="flex items-center gap-2 text-sm font-semibold">
            <i
              aria-hidden="true"
              class="i-lucide-users-round size-4 text-n-blue-11"
            />
            {{ t('CRM.ORGANIZATION_LAYOUT.NAV.teams') }}
          </h3>
        </header>
        <div class="divide-y divide-n-weak px-3">
          <button
            v-for="team in data.teams.slice(0, 4)"
            :key="team.id"
            type="button"
            class="flex w-full items-center gap-3 py-2 text-left text-sm hover:text-n-blue-11"
            @click="emit('navigate', { section: 'teams', id: team.id })"
          >
            <span class="flex shrink-0 -space-x-1.5">
              <span
                v-for="member in team.members.slice(0, 2)"
                :key="member.id"
                class="flex size-7 items-center justify-center rounded-full border-2 border-n-solid-2 bg-n-blue-3 text-[10px] font-semibold text-n-blue-11"
                :title="member.name"
              >
                {{ initials(member.name) }}
              </span>
              <span
                v-if="team.members.length > 2"
                class="flex size-7 items-center justify-center rounded-full border-2 border-n-solid-2 bg-n-slate-3 text-[10px] font-medium"
              >
                +{{ team.members.length - 2 }}
              </span>
              <i
                v-if="!team.members.length"
                aria-hidden="true"
                class="i-lucide-users-round size-6 text-n-blue-11"
              />
            </span>
            <span class="min-w-0 flex-1 break-words font-medium">
              {{ team.name }}
            </span>
            <span
              class="shrink-0 rounded-full bg-n-slate-3 px-2 py-1 text-[11px]"
            >
              {{ team.members_count }} {{ t('CRM.ORGANIZATION.MEMBERS') }}
            </span>
          </button>
          <p v-if="!data.teams.length" class="py-4 text-sm text-n-slate-11">
            {{ t('CRM.ORGANIZATION_LAYOUT.EMPTY') }}
          </p>
        </div>
        <button
          type="button"
          class="flex items-center gap-1 px-4 py-3 text-xs font-semibold text-n-blue-11"
          @click="emit('navigate', { section: 'teams' })"
        >
          {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.ALL_TEAMS') }}
          <i aria-hidden="true" class="i-lucide-arrow-right size-3.5" />
        </button>
      </section>
      <section :class="ui.panel">
        <header :class="ui.panelHeader">
          <h3 class="flex items-center gap-2 text-sm font-semibold">
            <i
              aria-hidden="true"
              class="i-lucide-target size-4 text-n-blue-11"
            />
            {{ t('CRM.ORGANIZATION_LAYOUT.NAV.coverage') }}
          </h3>
        </header>
        <div class="flex items-center gap-4 p-4">
          <span
            aria-hidden="true"
            class="hidden size-20 shrink-0 items-center justify-center rounded-3xl bg-n-teal-2 text-n-blue-11 sm:flex"
          >
            <i class="i-lucide-network size-12" />
          </span>
          <div class="min-w-0 space-y-3">
            <p class="text-xs leading-relaxed text-n-slate-11">
              {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.COVERAGE_HELP') }}
            </p>
            <div class="flex flex-wrap gap-2 text-xs font-medium">
              <span
                class="rounded-lg border border-n-teal-6 bg-n-teal-2 px-2.5 py-2 text-n-teal-11"
              >
                {{ t('CRM.ORGANIZATION.SCOPE_GROUP') }}
              </span>
              <span
                class="rounded-lg border border-n-blue-6 bg-n-blue-2 px-2.5 py-2 text-n-blue-11"
              >
                {{ t('CRM.ORGANIZATION.SCOPE_COMPANY') }}
              </span>
              <span
                class="rounded-lg border border-n-iris-6 bg-n-iris-2 px-2.5 py-2 text-n-iris-11"
              >
                {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.UNIT') }}
              </span>
            </div>
            <button
              type="button"
              :class="ui.primary"
              @click="emit('navigate', { section: 'coverage' })"
            >
              {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.MANAGE_COVERAGE') }}
            </button>
          </div>
        </div>
      </section>
    </div>
    <p :class="ui.note">
      <i
        aria-hidden="true"
        class="i-lucide-info mt-0.5 size-4 shrink-0 text-n-blue-11"
      />
      {{ t('CRM.ORGANIZATION_LAYOUT.PERMISSION_NOTE') }}
    </p>
    <OrganizationVisibility
      :group="data.group"
      :saving="saving"
      :actions="actions"
    />
    <button
      type="button"
      class="flex items-center gap-2 px-1 text-xs text-n-blue-11"
      @click="editGroup"
    >
      <i aria-hidden="true" class="i-lucide-settings-2 size-4 shrink-0" />
      {{ t('CRM.ORGANIZATION_LAYOUT.OVERVIEW.AUTHORITIES_LINK') }}
    </button>
  </div>
</template>
