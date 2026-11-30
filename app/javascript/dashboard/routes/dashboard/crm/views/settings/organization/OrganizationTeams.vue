<script setup>
import { computed, nextTick, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { ui, sameId, initials, scopeLabel, teamScopes } from './organizationUi';

const props = defineProps({
  data: { type: Object, required: true },
  saving: Boolean,
  actions: { type: Object, required: true },
  focusId: { type: [Number, String], default: null },
});
const emit = defineEmits(['navigate']);
const { t } = useI18n();
const text = key => t(`CRM.ORGANIZATION_LAYOUT.TEAM.${key}`);
const search = ref('');
const companyFilter = ref('');
const selectedId = ref(null);
const tab = ref('members');
const creating = ref(false);
const teamForm = reactive({ name: '', description: '' });
const memberSearch = ref('');
const addingMember = ref(false);
const memberId = ref('');

const teams = computed(() => props.data.teams);
const companies = computed(() => props.data.operating_companies);
const activeScopes = team => teamScopes(props.data, team.id);
const matches = (value, query) =>
  String(value || '')
    .toLocaleLowerCase()
    .includes(query.toLocaleLowerCase());
const filteredTeams = computed(() =>
  teams.value.filter(team => {
    const query = search.value.trim();
    const matchesSearch =
      matches(team.name, query) ||
      team.members.some(member => matches(member.name, query));
    const matchesCompany =
      !companyFilter.value ||
      activeScopes(team).some(
        scope =>
          scope.scope === 'GROUP' ||
          sameId(scope.company_id, companyFilter.value)
      );
    return matchesSearch && matchesCompany;
  })
);
const selectedTeam = computed(
  () =>
    filteredTeams.value.find(team => sameId(team.id, selectedId.value)) ||
    filteredTeams.value[0] ||
    null
);
const scopes = computed(() =>
  selectedTeam.value ? activeScopes(selectedTeam.value) : []
);
const filteredMembers = computed(() =>
  (selectedTeam.value?.members || []).filter(
    member =>
      matches(member.name, memberSearch.value.trim()) ||
      matches(member.email, memberSearch.value.trim())
  )
);
const availableMembers = computed(() =>
  props.data.users.filter(
    user =>
      !selectedTeam.value?.members.some(member => sameId(member.id, user.id))
  )
);
const coverage = team =>
  activeScopes(team)
    .map(scope => scopeLabel(scope, t))
    .join(' · ') || text('NO_COVERAGE');

const selectTeam = team => {
  selectedId.value = team.id;
  creating.value = false;
};
const startCreate = () => {
  creating.value = true;
};
const cancelCreate = () => {
  creating.value = false;
  Object.assign(teamForm, { name: '', description: '' });
};
const createTeam = async () => {
  const previousIds = teams.value.map(team => team.id);
  if (!(await props.actions.createTeam({ ...teamForm }))) return;
  await nextTick();
  const createdTeam = teams.value.find(team => !previousIds.includes(team.id));
  if (createdTeam) {
    search.value = '';
    companyFilter.value = '';
    selectedId.value = createdTeam.id;
  }
  cancelCreate();
};
const addMember = async () => {
  if (!selectedTeam.value || !memberId.value) return;
  if (!(await props.actions.addMember(selectedTeam.value, memberId.value)))
    return;
  memberId.value = '';
  addingMember.value = false;
};
const openCoverage = () =>
  emit('navigate', { section: 'coverage', id: selectedTeam.value?.id });

watch(
  () => props.focusId,
  id => {
    if (id === null) return;
    search.value = '';
    companyFilter.value = '';
    selectedId.value = id;
    creating.value = false;
  },
  { immediate: true }
);
watch(
  () => selectedTeam.value?.id,
  () => {
    tab.value = 'members';
    memberSearch.value = '';
    memberId.value = '';
    addingMember.value = false;
  }
);
</script>

<template>
  <section class="min-w-0 space-y-4" data-organization-section="teams">
    <header class="flex flex-wrap items-center justify-between gap-3">
      <h3 class="text-lg font-bold text-n-slate-12">{{ text('TITLE') }}</h3>
      <button
        type="button"
        :class="ui.primary"
        :disabled="saving"
        @click="startCreate"
      >
        <i class="i-lucide-plus size-4" aria-hidden="true" />
        {{ text('CREATE') }}
      </button>
    </header>

    <div class="flex flex-col gap-3 sm:flex-row sm:items-center">
      <label class="relative min-w-0 flex-1">
        <span class="sr-only">{{ text('SEARCH') }}</span>
        <i
          class="i-lucide-search pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-n-slate-11"
          aria-hidden="true"
        />
        <input
          v-model="search"
          type="search"
          :placeholder="text('SEARCH')"
          class="pl-9"
          :class="[ui.input]"
        />
      </label>
      <label class="flex items-center gap-3 text-sm font-medium sm:w-72">
        {{ t('CRM.ORGANIZATION.SCOPE_COMPANY') }}
        <select v-model="companyFilter" :class="ui.input">
          <option value="">{{ text('ALL_COMPANIES') }}</option>
          <option
            v-for="company in companies"
            :key="company.id"
            :value="company.id"
          >
            {{ company.name }}
          </option>
        </select>
      </label>
    </div>

    <div :class="ui.tableWrap">
      <table class="[&_td]:!py-1" :class="[ui.table]">
        <thead>
          <tr>
            <th scope="col" :class="ui.th">
              {{ text('TEAM') }}
            </th>
            <th scope="col" :class="ui.th">
              {{ text('MEMBERS') }}
            </th>
            <th scope="col" :class="ui.th">
              {{ text('COVERAGE') }}
            </th>
            <th scope="col" class="text-right" :class="[ui.th]">
              {{ t('CRM.ORGANIZATION.ACTIONS') }}
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="team in filteredTeams"
            :key="team.id"
            :class="ui.row(!creating && sameId(team.id, selectedTeam?.id))"
          >
            <td :class="ui.td">
              <button
                type="button"
                class="inline-flex items-center gap-3 text-left font-semibold"
                :aria-pressed="!creating && sameId(team.id, selectedTeam?.id)"
                :disabled="saving"
                @click="selectTeam(team)"
              >
                <i
                  class="i-lucide-users-round size-5 shrink-0 text-n-blue-11"
                  aria-hidden="true"
                />
                {{ team.name }}
              </button>
            </td>
            <td :class="ui.td">
              <span
                class="whitespace-nowrap rounded-full bg-n-slate-3 px-2 py-1 text-xs font-medium"
              >
                {{ team.members_count }} {{ t('CRM.ORGANIZATION.MEMBERS') }}
              </span>
            </td>
            <td class="max-w-xs break-words text-n-slate-11" :class="[ui.td]">
              {{ coverage(team) }}
            </td>
            <td class="text-right" :class="[ui.td]">
              <button
                type="button"
                class="!min-h-7 !py-1 text-xs"
                :class="[ui.secondary]"
                :disabled="saving"
                :aria-label="
                  t('CRM.ORGANIZATION_LAYOUT.TEAM.OPEN', { name: team.name })
                "
                @click="selectTeam(team)"
              >
                <i class="i-lucide-list-filter size-4" aria-hidden="true" />
                {{ text('MANAGE') }}
              </button>
            </td>
          </tr>
        </tbody>
      </table>
      <p
        v-if="!filteredTeams.length"
        class="px-4 py-8 text-center text-sm text-n-slate-11"
      >
        {{ teams.length ? text('NO_RESULTS') : text('EMPTY') }}
      </p>
    </div>

    <form v-if="creating" :class="ui.panel" @submit.prevent="createTeam">
      <header :class="ui.panelHeader">
        <div class="flex items-center gap-3">
          <i
            class="i-lucide-users-round size-5 text-n-blue-11"
            aria-hidden="true"
          />
          <h4 class="font-bold">{{ text('CREATE') }}</h4>
        </div>
      </header>
      <fieldset :disabled="saving" class="grid gap-4 p-4 sm:grid-cols-2">
        <label :class="ui.label">
          {{ t('CRM.ORGANIZATION.DEPARTMENT_NAME') }}
          <input v-model="teamForm.name" required :class="ui.input" />
        </label>
        <label :class="ui.label">
          {{ t('CRM.ORGANIZATION.DESCRIPTION') }}
          <input v-model="teamForm.description" :class="ui.input" />
        </label>
        <p class="sm:col-span-2" :class="[ui.note]">
          <i class="i-lucide-info size-4 shrink-0" aria-hidden="true" />
          {{ text('NATIVE_HELP') }}
        </p>
        <footer class="flex justify-end gap-2 sm:col-span-2">
          <button type="button" :class="ui.secondary" @click="cancelCreate">
            {{ t('CRM.CANCEL') }}
          </button>
          <button type="submit" :class="ui.primary">
            {{ text('CREATE') }}
          </button>
        </footer>
      </fieldset>
    </form>

    <article v-else-if="selectedTeam" :class="ui.panel">
      <header :class="ui.panelHeader">
        <div class="flex min-w-0 items-center gap-3">
          <span
            class="flex size-10 shrink-0 items-center justify-center rounded-xl bg-n-blue-3 text-n-blue-11"
          >
            <i class="i-lucide-users-round size-6" aria-hidden="true" />
          </span>
          <div class="min-w-0">
            <h4 class="break-words text-base font-bold">
              {{
                t('CRM.ORGANIZATION_LAYOUT.TEAM.DETAIL_TITLE', {
                  name: selectedTeam.name,
                })
              }}
            </h4>
            <p class="mt-0.5 text-xs text-n-slate-11">
              {{ text('NATIVE_HELP') }}
            </p>
          </div>
        </div>
        <RouterLink
          :to="{
            name: 'settings_teams_edit',
            params: { accountId: data.group.id, teamId: selectedTeam.id },
          }"
          :class="ui.secondary"
        >
          <i class="i-lucide-pencil size-4" aria-hidden="true" />
          {{ text('EDIT') }}
        </RouterLink>
      </header>

      <div class="space-y-3 p-3 sm:p-4">
        <nav :class="ui.tabs" :aria-label="text('DETAIL_NAV')">
          <button
            v-for="item in ['members', 'details', 'coverage']"
            :key="item"
            type="button"
            :class="ui.tab(tab === item)"
            :aria-pressed="tab === item"
            @click="tab = item"
          >
            {{ text('TABS.' + item) }}
          </button>
        </nav>

        <div
          v-if="tab === 'members'"
          class="grid min-w-0 gap-4 xl:grid-cols-[minmax(0,2fr)_minmax(220px,1fr)]"
        >
          <div class="min-w-0 space-y-3">
            <div class="flex flex-col gap-3 sm:flex-row">
              <button
                type="button"
                :class="ui.primary"
                :disabled="saving"
                :aria-expanded="addingMember"
                @click="addingMember = !addingMember"
              >
                <i class="i-lucide-plus size-4" aria-hidden="true" />
                {{ text('ADD_MEMBERS') }}
              </button>
              <label class="relative min-w-0 flex-1">
                <span class="sr-only">{{ text('SEARCH_MEMBER') }}</span>
                <i
                  class="i-lucide-search pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-n-slate-11"
                  aria-hidden="true"
                />
                <input
                  v-model="memberSearch"
                  type="search"
                  :placeholder="text('SEARCH_MEMBER')"
                  class="pl-9"
                  :class="[ui.input]"
                />
              </label>
            </div>
            <form
              v-if="addingMember"
              class="flex flex-wrap gap-2 rounded-lg border border-n-weak bg-n-blue-2 p-3"
              @submit.prevent="addMember"
            >
              <label class="min-w-0 flex-1">
                <span class="sr-only">
                  {{ t('CRM.ORGANIZATION.ADD_MEMBER') }}
                </span>
                <select
                  v-model="memberId"
                  required
                  :disabled="saving"
                  :class="ui.input"
                >
                  <option value="">
                    {{ t('CRM.ORGANIZATION.SELECT_USER') }}
                  </option>
                  <option
                    v-for="user in availableMembers"
                    :key="user.id"
                    :value="user.id"
                  >
                    {{ user.name }}
                  </option>
                </select>
              </label>
              <button
                type="submit"
                :class="ui.primary"
                :disabled="saving || !memberId"
              >
                {{ t('CRM.ORGANIZATION.ADD') }}
              </button>
              <p
                v-if="!availableMembers.length"
                class="w-full text-xs text-n-slate-11"
              >
                {{ text('NO_AVAILABLE_MEMBERS') }}
              </p>
            </form>
            <div :class="ui.tableWrap">
              <table class="w-full min-w-[440px] text-sm [&_td]:!py-1">
                <thead>
                  <tr>
                    <th scope="col" :class="ui.th">
                      {{ text('COLLABORATOR') }}
                    </th>
                    <th scope="col" :class="ui.th">
                      {{ text('EMAIL') }}
                    </th>
                    <th scope="col" class="text-right" :class="[ui.th]">
                      {{ t('CRM.ORGANIZATION.ACTIONS') }}
                    </th>
                  </tr>
                </thead>
                <tbody>
                  <tr
                    v-for="member in filteredMembers"
                    :key="member.id"
                    :class="ui.row(false)"
                  >
                    <td :class="ui.td">
                      <span class="flex items-center gap-2 font-medium">
                        <span
                          class="flex size-7 shrink-0 items-center justify-center rounded-full bg-n-blue-3 text-xs font-semibold text-n-blue-11"
                          aria-hidden="true"
                        >
                          {{ initials(member.name) }}
                        </span>
                        {{ member.name }}
                      </span>
                    </td>
                    <td
                      class="break-all text-xs text-n-slate-11"
                      :class="[ui.td]"
                    >
                      {{ member.email }}
                    </td>
                    <td class="text-right" :class="[ui.td]">
                      <button
                        type="button"
                        class="!min-h-7 !py-1 text-xs"
                        :class="[ui.secondary]"
                        :disabled="saving"
                        :aria-label="
                          t('CRM.ORGANIZATION_LAYOUT.TEAM.REMOVE_LABEL', {
                            name: member.name,
                          })
                        "
                        @click="actions.removeMember(selectedTeam, member)"
                      >
                        {{ text('REMOVE') }}
                      </button>
                    </td>
                  </tr>
                </tbody>
              </table>
              <p
                v-if="!filteredMembers.length"
                class="p-6 text-center text-sm text-n-slate-11"
              >
                {{
                  selectedTeam.members.length
                    ? text('NO_MEMBER_RESULTS')
                    : text('NO_MEMBERS')
                }}
              </p>
            </div>
          </div>

          <aside class="self-start" :class="[ui.panel]">
            <h5 :class="ui.panelHeader">
              <span class="flex items-center gap-2 font-semibold">
                <i
                  class="i-lucide-target size-5 text-n-blue-11"
                  aria-hidden="true"
                />
                {{ text('AREA') }}
              </span>
            </h5>
            <div class="space-y-3 p-3">
              <ul v-if="scopes.length" class="space-y-2">
                <li
                  v-for="scope in scopes"
                  :key="scope.id"
                  class="rounded-lg border border-n-weak bg-n-solid-2 px-3 py-2 text-sm"
                >
                  {{ scopeLabel(scope, t) }}
                </li>
              </ul>
              <p v-else class="text-sm text-n-slate-11">
                {{ text('NO_COVERAGE') }}
              </p>
              <button
                type="button"
                class="w-full justify-center"
                :class="[ui.secondary]"
                @click="openCoverage"
              >
                <i class="i-lucide-pencil size-4" aria-hidden="true" />
                {{ text('EDIT_COVERAGE') }}
              </button>
            </div>
          </aside>
        </div>

        <dl
          v-else-if="tab === 'details'"
          class="grid gap-4 rounded-lg border border-n-weak p-4 sm:grid-cols-2"
        >
          <div>
            <dt class="text-xs font-medium text-n-slate-11">
              {{ t('CRM.ORGANIZATION.NAME') }}
            </dt>
            <dd class="mt-1 font-semibold">{{ selectedTeam.name }}</dd>
          </div>
          <div>
            <dt class="text-xs font-medium text-n-slate-11">
              {{ text('MEMBERS') }}
            </dt>
            <dd class="mt-1 font-semibold">{{ selectedTeam.members_count }}</dd>
          </div>
          <div class="sm:col-span-2">
            <dt class="text-xs font-medium text-n-slate-11">
              {{ t('CRM.ORGANIZATION.DESCRIPTION') }}
            </dt>
            <dd class="mt-1 whitespace-pre-line text-sm">
              {{
                selectedTeam.description || t('CRM.ORGANIZATION.NO_DESCRIPTION')
              }}
            </dd>
          </div>
        </dl>

        <div v-else class="space-y-3 rounded-lg border border-n-weak p-4">
          <div class="flex flex-wrap items-center justify-between gap-3">
            <h5 class="flex items-center gap-2 font-semibold">
              <i
                class="i-lucide-target size-5 text-n-blue-11"
                aria-hidden="true"
              />
              {{ text('AREA') }}
            </h5>
            <button type="button" :class="ui.secondary" @click="openCoverage">
              {{ text('EDIT_COVERAGE') }}
            </button>
          </div>
          <ul v-if="scopes.length" class="flex flex-wrap gap-2">
            <li
              v-for="scope in scopes"
              :key="scope.id"
              class="rounded-lg border border-n-weak bg-n-blue-2 px-3 py-2 text-sm"
            >
              {{ scopeLabel(scope, t) }}
            </li>
          </ul>
          <p v-else class="text-sm text-n-slate-11">
            {{ text('NO_COVERAGE') }}
          </p>
        </div>

        <p :class="ui.note">
          <i class="i-lucide-info size-4 shrink-0" aria-hidden="true" />
          {{ text('PERMISSION_NOTE') }}
        </p>
      </div>
    </article>
  </section>
</template>
