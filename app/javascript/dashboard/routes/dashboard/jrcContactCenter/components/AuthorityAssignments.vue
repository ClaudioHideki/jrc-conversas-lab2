<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import AgentModuleMatrix from './AgentModuleMatrix.vue';
import NativeRolePermissions from './NativeRolePermissions.vue';
import API from 'dashboard/api/jrcContactCenter';
import { useMapGetter } from 'dashboard/composables/store';
import TeamRosterWithdrawalConfirmation from './TeamRosterWithdrawalConfirmation.vue';
import {
  teamRosterReviewAuthority,
  useTeamRosterWithdrawalReview,
} from '../composables/useTeamRosterWithdrawalReview';
import { CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/contactCenterPermissions';
import ConfigurationRevisionConflict from './ConfigurationRevisionConflict.vue';
import TeamSupervisionEditor from './TeamSupervisionEditor.vue';
import { useConfigurationRevision } from '../composables/useConfigurationRevision';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  readOnly: { type: Boolean, default: false },
  subjectType: {
    type: String,
    required: true,
    validator: value => ['users', 'teams'].includes(value),
  },
});
const emit = defineEmits(['changed']);
const { t } = useI18n();
const currentUser = useMapGetter('getCurrentUser');
const route = useRoute();
const router = useRouter();
const label = key => t(`JRC_CONTACT_CENTER.ACCESS.${key}`);
const permissionLabel = key =>
  t(`CUSTOM_ROLE.PERMISSIONS.${key.toUpperCase()}`);
const reviewText = {
  title: t('JRC_CONTACT_CENTER.ADMIN.ROLE_REVIEW_TITLE'),
  unchanged: t('JRC_CONTACT_CENTER.ADMIN.ROLE_REVIEW_UNCHANGED'),
  server: t('JRC_CONTACT_CENTER.CONFIGURATION_REVISION.SERVER'),
  draft: t('JRC_CONTACT_CENTER.CONFIGURATION_REVISION.DRAFT'),
  yes: t('JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.YES'),
  no: t('JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.NO'),
};
const resource = computed(() => `access_${props.subjectType}`);
const users = computed(() => props.subjectType === 'users');
const teamIdentity = row => {
  if (typeof row.team_identity === 'string') return row.team_identity;
  return Number.isSafeInteger(row.id) && row.id > 0 ? String(row.id) : '';
};
const teamSummary = row =>
  t('JRC_CONTACT_CENTER.TEAM_SUPERVISION.SUMMARY', {
    name:
      row.primary_supervisor || t('JRC_CONTACT_CENTER.TEAM_SUPERVISION.NONE'),
    count: row.additional_supervisor_count,
  });
const query = suffix => route.query[`${resource.value}_${suffix}`];
const page = computed(() => Math.max(1, Number(query('page')) || 1));
const q = ref('');
const status = ref('');
const items = ref([]);
const meta = ref({ page: 1, pages: 0, total: 0 });
const loading = ref(false);
const error = ref(false);
const dialog = ref(null);
const selected = ref(null);
const inheritedOrigins = permission =>
  (selected.value?.origins?.teams || [])
    .filter(team => team.permissions.includes(permission))
    .map(team => team.name)
    .join(' · ');
const opening = ref(false);
const saving = ref(false);
const saveError = ref(false);
const draft = ref({ eligible: false, allowed: [], denied: [] });
const reviewedDraft = ref('');
const fingerprint = () => JSON.stringify(draft.value);
const teamWithdrawal = useTeamRosterWithdrawalReview({
  accountId: computed(() => props.accountId),
  teamId: computed(() => (users.value ? null : selected.value?.id)),
  agentsList: computed(() => []),
  authority: computed(() => ({
    ...teamRosterReviewAuthority(currentUser.value, props.accountId),
    draft: fingerprint(),
  })),
  operation: 'deactivate_source',
});
const reviewed = computed(() => reviewedDraft.value === fingerprint());
const revision = useConfigurationRevision({
  accountId: computed(() => props.accountId),
  resource,
  draft,
});
const category = ref('modules');
const matrixText = key => t(`JRC_CONTACT_CENTER.MODULE_MATRIX.${key}`);
const actionCategory = key => {
  if (/_(monitor|quality_review|recordings_\w+)$/.test(key)) return 'special';
  if (/_(publish|approve|audit)$/.test(key)) return 'pabx';
  return 'additional';
};
const accessChanges = source => {
  if (!source.module_access || !draft.value.module_denied) return [];
  const previous = source.module_access.denied;
  const next = draft.value.module_denied;
  const keys = new Set([...previous, ...next]);
  const changes = [];
  keys.forEach(value => {
    if (previous.includes(value) === next.includes(value)) return;
    const [name, action] = value.split('.');
    changes.push({
      key: 'module:' + value,
      label:
        matrixText('MODULES.' + name) + ' · ' + matrixText('ACTIONS.' + action),
      before: matrixText(previous.includes(value) ? 'BLOCKED' : 'INHERIT'),
      after: matrixText(next.includes(value) ? 'BLOCKED' : 'INHERIT'),
    });
  });
  if (source.module_access.projects_enabled !== draft.value.projects_enabled) {
    changes.push({
      key: 'projects_enabled',
      label: matrixText('PROJECTS_ENABLED'),
      before: source.module_access.projects_enabled
        ? reviewText.yes
        : reviewText.no,
      after: draft.value.projects_enabled ? reviewText.yes : reviewText.no,
    });
  }
  return changes;
};
const reviewChanges = computed(() => {
  const source = revision.state.latest || selected.value;
  if (!source) return [];
  const fields = users.value ? ['allowed', 'denied'] : ['allowed'];
  const changes = fields.flatMap(field => {
    const previous = source[field] || [];
    const next = draft.value[field];
    const changed = [
      ...next.filter(permission => !previous.includes(permission)),
      ...previous.filter(permission => !next.includes(permission)),
    ];
    const origin = {
      allowed: users.value ? 'ALLOWED' : 'TEAM_ALLOWED',
      denied: 'DENIED',
    }[field];
    return changed.map(permission => ({
      key: `${field}:${permission}`,
      label: `${label(origin)} · ${permissionLabel(permission)}`,
      before: previous.includes(permission) ? reviewText.yes : reviewText.no,
      after: next.includes(permission) ? reviewText.yes : reviewText.no,
    }));
  });
  const state = users.value
    ? {
        key: 'eligible',
        label: label('ELIGIBILITY'),
        before: source.eligible,
        after: draft.value.eligible,
        enabled: 'ELIGIBLE',
        disabled: 'PENDING',
      }
    : {
        key: 'active',
        label: label('TEAM_STATUS'),
        before: source.active !== false,
        after: draft.value.active,
        enabled: 'TEAM_ACTIVE',
        disabled: 'TEAM_INACTIVE',
      };
  if (state.before !== state.after) {
    changes.unshift({
      key: state.key,
      label: state.label,
      before: label(state.before ? state.enabled : state.disabled),
      after: label(state.after ? state.enabled : state.disabled),
    });
  }
  return [...accessChanges(source), ...changes];
});
const canSave = computed(
  () =>
    !props.readOnly &&
    selected.value &&
    revision.state.required &&
    String(revision.state.id) === String(selected.value.id) &&
    revision.canSave.value &&
    reviewed.value &&
    teamWithdrawal.canSave.value &&
    !saving.value
);
let generation = 0;
const changeQuery = values =>
  router.replace({ query: { ...route.query, ...values } });
const search = () =>
  changeQuery({
    [`${resource.value}_q`]: q.value || undefined,
    [`${resource.value}_status`]: status.value || undefined,
    [`${resource.value}_page`]: 1,
  });
const changePage = value => changeQuery({ [`${resource.value}_page`]: value });
const clear = () => {
  q.value = '';
  status.value = '';
  search();
};
const load = async () => {
  generation += 1;
  const version = generation;
  items.value = [];
  meta.value = { page: page.value, pages: 0, total: 0 };
  error.value = false;
  loading.value = true;
  try {
    const response = await API.accessAuthorizations(
      props.accountId,
      props.subjectType,
      {
        page: page.value,
        per_page: 20,
        q: query('q') || '',
        status: query('status') || '',
      }
    );
    if (version !== generation) return;
    items.value = response.data.items;
    meta.value = response.data.meta;
  } catch {
    if (version === generation) error.value = true;
  } finally {
    if (version === generation) loading.value = false;
  }
};
const open = async row => {
  if (opening.value || saving.value) return;
  generation += 1;
  const version = generation;
  opening.value = true;
  saveError.value = false;
  try {
    const response = await API.configurationRecord(
      props.accountId,
      resource.value,
      row.id
    );
    if (version !== generation) return;
    selected.value = response.data.item;
    const source = selected.value;
    draft.value = {
      allowed: [...source.allowed],
      ...(users.value
        ? { eligible: source.eligible, denied: [...source.denied] }
        : { active: source.active !== false }),
    };
    category.value = 'modules';
    if (users.value && source.module_access?.editable && !props.readOnly) {
      draft.value.module_denied = [...source.module_access.denied];
      draft.value.projects_enabled = source.module_access.projects_enabled;
    }
    reviewedDraft.value = '';
    teamWithdrawal.clear();
    revision.capture(source);
    dialog.value.open();
  } catch {
    if (version === generation) error.value = true;
  } finally {
    if (version === generation) opening.value = false;
  }
};
const save = async () => {
  if (!canSave.value) return;
  const version = generation;
  const requestKey = teamWithdrawal.fingerprint();
  saving.value = true;
  saveError.value = false;
  try {
    await API.saveAccessAuthorization(
      props.accountId,
      props.subjectType,
      selected.value.id,
      draft.value,
      { ...revision.options(), ...teamWithdrawal.options() }
    );
    if (version !== generation) return;
    dialog.value.close();
    selected.value = null;
    saving.value = false;
    emit('changed');
    await load();
  } catch (failure) {
    if (version !== generation) return;
    saveError.value = !(
      teamWithdrawal.handleError(failure, requestKey) ||
      revision.handleError(failure)
    );
    reviewedDraft.value = '';
  } finally {
    if (version === generation || !selected.value) saving.value = false;
  }
};
watch(
  [
    () => props.accountId,
    () => props.readOnly,
    () =>
      JSON.stringify(
        teamRosterReviewAuthority(currentUser.value, props.accountId)
      ),
    resource,
    page,
    () => query('q'),
    () => query('status'),
  ],
  () => {
    dialog.value?.close();
    selected.value = null;
    opening.value = false;
    saving.value = false;
    q.value = query('q') || '';
    status.value = query('status') || '';
    teamWithdrawal.clear();
    revision.capture(null);
    load();
  },
  { immediate: true }
);
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <section class="min-w-0 space-y-4" data-authority-assignments>
    <p class="rounded-lg bg-n-blue-2 p-3 text-sm text-n-blue-11">
      {{ label('SCOPE') }}
    </p>
    <form
      class="grid grid-cols-1 gap-3 rounded-xl border border-blue-100 bg-n-solid-2 p-3 shadow-sm sm:flex sm:flex-wrap sm:items-end dark:border-blue-900"
      data-authority-filters
      @submit.prevent="search"
    >
      <label class="block min-w-0 text-sm text-n-slate-12 sm:flex-1">
        {{ t('JRC_CONTACT_CENTER.ADMIN.SEARCH') }}
        <input
          v-model="q"
          class="mt-1 block w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
        />
      </label>
      <label class="block min-w-0 text-sm text-n-slate-12">
        {{ label(users ? 'ELIGIBILITY' : 'TEAM_STATUS') }}
        <select
          v-model="status"
          class="mt-1 block w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
        >
          <option value="">{{ label('ALL') }}</option>
          <template v-if="users">
            <option value="eligible">{{ label('ELIGIBLE') }}</option>
            <option value="pending">{{ label('PENDING') }}</option>
          </template>
          <template v-else>
            <option value="active">{{ label('TEAM_ACTIVE') }}</option>
            <option value="inactive">{{ label('TEAM_INACTIVE') }}</option>
          </template>
        </select>
      </label>
      <button
        type="submit"
        class="rounded-lg bg-n-brand px-3 py-2 text-sm text-white"
      >
        {{ label('FILTER') }}
      </button>
      <button
        type="button"
        class="rounded-lg border border-n-weak px-3 py-2 text-sm text-n-slate-12"
        @click="clear"
      >
        {{ label('CLEAR') }}
      </button>
    </form>
    <p v-if="loading || opening" role="status" class="text-sm text-n-slate-11">
      {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
    </p>
    <p v-else-if="error" role="alert" class="text-sm text-n-ruby-11">
      {{ t('JRC_CONTACT_CENTER.COMMON.ERROR') }}
    </p>
    <ul v-else class="space-y-2">
      <li
        v-for="row in items"
        :key="!users && teamIdentity(row) ? teamIdentity(row) : row.id"
        class="flex min-w-0 flex-col gap-3 rounded-xl border border-blue-100 bg-n-solid-2 p-3 shadow-sm hover:border-blue-300 dark:border-blue-900 sm:flex-row sm:flex-wrap sm:items-center sm:justify-between"
        :data-authority-row="row.id"
      >
        <div class="min-w-0 w-full sm:w-auto sm:flex-1" data-authority-row-text>
          <p class="break-words font-medium text-n-slate-12">{{ row.name }}</p>
          <p class="text-sm text-n-slate-11">
            {{
              users
                ? label(row.eligible ? 'ELIGIBLE' : 'PENDING')
                : label(row.active === false ? 'TEAM_INACTIVE' : 'TEAM_ACTIVE')
            }}
          </p>
          <p
            v-if="!users && Number.isInteger(row.additional_supervisor_count)"
            class="break-words text-sm text-n-slate-11"
            :data-team-supervision-summary="teamIdentity(row)"
          >
            {{ teamSummary(row) }}
          </p>
        </div>
        <div
          class="flex min-w-0 flex-wrap items-center gap-2 sm:shrink-0"
          data-authority-row-actions
        >
          <TeamSupervisionEditor
            v-if="!readOnly && !users && teamIdentity(row)"
            :account-id="accountId"
            :team-id="teamIdentity(row)"
            :team-name="row.name"
            @changed="load"
            @denied="load"
          />
          <button
            type="button"
            :disabled="opening"
            class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
            :data-edit-authority="row.id"
            @click="open(row)"
          >
            {{
              readOnly ? t('JRC_CONTACT_CENTER.ADMIN.CONSULT') : label('EDIT')
            }}
          </button>
        </div>
      </li>
      <li v-if="!items.length" class="text-sm text-n-slate-11">
        {{ label('EMPTY') }}
      </li>
    </ul>
    <nav
      class="flex flex-wrap items-center gap-3 text-sm text-n-slate-12"
      :aria-label="label('PAGINATION')"
    >
      <span
        >{{ label('TOTAL') }} {{ meta.total }} · {{ label('PAGE') }}
        {{ meta.page }}</span
      >
      <button
        type="button"
        :disabled="page <= 1 || loading"
        class="rounded-lg border border-n-weak px-3 py-2 disabled:opacity-40"
        @click="changePage(page - 1)"
      >
        {{ label('PREVIOUS') }}
      </button>
      <button
        type="button"
        :disabled="page >= meta.pages || loading"
        class="rounded-lg border border-n-weak px-3 py-2 disabled:opacity-40"
        @click="changePage(page + 1)"
      >
        {{ label('NEXT') }}
      </button>
    </nav>
    <Dialog
      ref="dialog"
      :title="selected?.module_access ? matrixText('TITLE') : label('TITLE')"
      :width="selected?.module_access ? '5xl' : '2xl'"
      :confirm-button-label="label('SAVE')"
      :cancel-button-label="label('CANCEL')"
      :show-confirm-button="!readOnly"
      :disable-confirm-button="!canSave"
      :is-loading="saving"
      :dismissible="!saving"
      :show-cancel-button="!saving"
      contained
      use-form
      @confirm="save"
    >
      <div
        v-if="selected"
        class="min-w-0 space-y-4 text-[#071451] dark:text-blue-50"
        data-authority-editor
      >
        <h3
          class="flex min-w-0 items-center gap-3 break-words text-xl font-extrabold tracking-tight text-blue-950 dark:text-blue-100"
        >
          <span
            aria-hidden="true"
            class="grid size-10 shrink-0 place-items-center rounded-xl bg-gradient-to-b from-blue-500 to-blue-800 text-white shadow-md"
            ><span class="i-lucide-user-cog size-6" /></span
          >{{ selected.name }}
        </h3>
        <p class="text-sm text-n-slate-11">{{ label('PRECEDENCE') }}</p>
        <p
          v-if="users && selected.origins"
          class="break-words text-sm text-n-slate-11"
          data-profile-origin
        >
          {{ label('PROFILE') }}:
          {{ selected.origins.profile?.name || label('NATIVE_PROFILE') }}
        </p>
        <AgentModuleMatrix
          v-if="users && selected.module_access"
          :access="selected.module_access"
          :read-only="readOnly"
          :denied="draft.module_denied ?? selected.module_access.denied"
          :projects-enabled="
            draft.projects_enabled ?? selected.module_access.projects_enabled
          "
          :category="category"
          @category="category = $event"
          @change="draft.module_denied = $event"
          @projects="draft.projects_enabled = $event"
        />
        <template v-if="readOnly && !selected.module_access">
          <h4 class="text-sm font-semibold">
            {{
              t(
                users
                  ? 'JRC_CONTACT_CENTER.ADMIN.USER_RIGHTS'
                  : 'JRC_CONTACT_CENTER.ADMIN.TEAM_RIGHTS'
              )
            }}
          </h4>
          <NativeRolePermissions
            read-only
            :permissions="CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS"
            :model-value="users ? selected.effective : selected.allowed"
            :permission-label="permissionLabel"
          />
          <h4 class="text-sm font-semibold">
            {{ t('JRC_CONTACT_CENTER.ADMIN.RIGHT_SOURCES') }}
          </h4>
        </template>
        <p v-if="saveError" role="alert" class="text-sm text-n-ruby-11">
          {{ t('JRC_CONTACT_CENTER.ADMIN.SAVE_ERROR') }}
        </p>
        <ConfigurationRevisionConflict
          v-if="!readOnly"
          :state="revision.state"
          :draft="draft"
          :resource="resource"
          :reviewed="revision.reviewed()"
          @reload="revision.reload"
          @review="revision.review"
        />
        <label
          v-if="users"
          class="flex items-start gap-2 rounded-lg bg-n-amber-2 p-3 text-sm text-n-amber-11"
        >
          <input
            v-model="draft.eligible"
            :disabled="readOnly"
            type="checkbox"
            data-user-eligible
          />
          <span>{{ label('ACTIVATE') }}</span>
        </label>
        <template v-if="!users">
          <p class="text-sm text-n-slate-11">
            {{ label('TEAM_LOCAL_STATUS') }}
          </p>
          <label
            class="flex items-start gap-2 rounded-lg bg-n-amber-2 p-3 text-sm text-n-amber-11"
          >
            <input
              v-model="draft.active"
              :disabled="readOnly"
              type="checkbox"
              data-team-source-active
            />
            <span>{{ label('TEAM_ACTIVE') }}</span>
          </label>
          <TeamRosterWithdrawalConfirmation
            v-if="teamWithdrawal.state.review || teamWithdrawal.state.error"
            :state="teamWithdrawal.state"
            :busy="saving"
            @confirm="teamWithdrawal.state.confirmed = $event"
          />
        </template>
        <p
          v-if="
            users &&
            selected.origins?.teams?.some(team => team.active === false)
          "
          class="text-sm text-n-amber-11"
          data-inactive-team-origins
        >
          {{
            t('JRC_CONTACT_CENTER.ACCESS.INACTIVE_ORIGINS', {
              teams: selected.origins.teams
                .filter(team => team.active === false)
                .map(team => team.name)
                .join(' · '),
            })
          }}
        </p>
        <fieldset
          v-for="permission in CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS"
          v-show="
            !selected.module_access || category === actionCategory(permission)
          "
          :key="permission"
          :disabled="readOnly"
          class="min-w-0 space-y-2 rounded-xl border border-n-weak p-3"
        >
          <legend class="px-1 text-sm font-medium">
            {{ permissionLabel(permission) }}
          </legend>
          <div v-if="users" class="flex flex-wrap gap-2 text-xs">
            <span
              v-if="selected.profile.includes(permission)"
              class="rounded bg-n-blue-3 px-2 py-1 text-n-blue-11"
              >{{ label('PROFILE') }}</span
            >
            <span
              v-if="selected.inherited.includes(permission)"
              class="rounded bg-n-blue-3 px-2 py-1 text-n-blue-11"
              >{{ label('INHERITED') }}</span
            >
            <span
              v-if="selected.effective.includes(permission)"
              class="rounded bg-n-amber-3 px-2 py-1 text-n-amber-11"
              >{{ label('EFFECTIVE') }}</span
            >
          </div>
          <p
            v-if="users && inheritedOrigins(permission)"
            class="break-words text-xs text-n-slate-11"
            :data-inherited-origin="permission"
          >
            {{ label('INHERITED_FROM') }}: {{ inheritedOrigins(permission) }}
          </p>
          <label class="flex items-start gap-2 text-sm"
            ><input
              v-model="draft.allowed"
              type="checkbox"
              :value="permission"
              :data-allow="permission"
            /><span>{{
              label(users ? 'ALLOWED' : 'TEAM_ALLOWED')
            }}</span></label
          >
          <div v-if="users">
            <label class="flex items-start gap-2 text-sm">
              <input
                v-model="draft.denied"
                type="checkbox"
                :value="permission"
                :data-deny="permission"
              />
              <span>{{ label('DENIED') }}</span>
            </label>
          </div>
        </fieldset>
        <template v-if="!readOnly">
          <p class="text-sm text-n-slate-11">{{ label('SERVER_VALIDATES') }}</p>
          <section
            class="min-w-0 space-y-3 rounded-xl border border-n-blue-6 bg-n-blue-2 p-3 text-sm"
            data-authority-review
          >
            <h4 class="font-semibold">{{ reviewText.title }}</h4>
            <ul v-if="reviewChanges.length" class="space-y-3">
              <li
                v-for="change in reviewChanges"
                :key="change.key"
                class="min-w-0"
                :data-authority-change="change.key"
              >
                <p class="break-words font-medium">{{ change.label }}</p>
                <dl class="mt-2 grid min-w-0 gap-3 sm:grid-cols-2">
                  <div class="min-w-0">
                    <dt class="text-n-slate-11">{{ reviewText.server }}</dt>
                    <dd class="break-words" data-authority-before>
                      {{ change.before }}
                    </dd>
                  </div>
                  <div class="min-w-0">
                    <dt class="text-n-slate-11">{{ reviewText.draft }}</dt>
                    <dd class="break-words" data-authority-after>
                      {{ change.after }}
                    </dd>
                  </div>
                </dl>
              </li>
            </ul>
            <p v-else data-authority-unchanged>{{ reviewText.unchanged }}</p>
          </section>
          <label
            class="flex items-start gap-2 rounded-lg border border-n-blue-6 p-3 text-sm"
          >
            <input
              type="checkbox"
              :checked="reviewed"
              data-review-authority
              @change="
                reviewedDraft = $event.target.checked ? fingerprint() : ''
              "
            />
            <span>{{ label('REVIEW') }}</span>
          </label>
        </template>
      </div>
    </Dialog>
  </section>
</template>
