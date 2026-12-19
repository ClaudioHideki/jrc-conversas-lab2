<script setup>
import { computed, ref, useId } from 'vue';
import { useI18n } from 'vue-i18n';
import Input from 'dashboard/components-next/input/Input.vue';
import {
  CRM_CUSTOM_ROLE_PERMISSIONS,
  CONVERSATION_PERMISSIONS,
  CONTACT_PERMISSIONS,
  REPORTS_PERMISSIONS,
  PORTAL_PERMISSIONS,
} from 'dashboard/constants/permissions';
import { CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/contactCenterPermissions';
import { RELATIONSHIP_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/relationshipPermissions';
import { SERVICE_DESK_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/serviceDeskPermissions';
import { PROJECT_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/projectPermissions';
import { APPROVAL_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/approvalPermissions';
import { nativeRoleAction, nativeRoleActions } from './nativeRoleActions';

const props = defineProps({
  readOnly: { type: Boolean, default: false },
  permissions: { type: Array, required: true },
  modelValue: { type: Array, required: true },
  permissionLabel: { type: Function, required: true },
});
const emit = defineEmits(['update:modelValue']);
const { t } = useI18n();
const id = useId();
const selected = ref('modules');
const permissionSearch = ref('');
const normalizeSearch = value =>
  value
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase();
const searchTerm = computed(() =>
  normalizeSearch(permissionSearch.value.trim())
);
const selectedPermissions = computed({
  get: () => props.modelValue,
  set: value => {
    if (!props.readOnly) emit('update:modelValue', value);
  },
});

// Categories only organize the native catalog. They never add or imply grants.
const categoryByPermission = new Map([
  ['jrc_contact_center_monitor', 'special'],
  ['jrc_contact_center_recordings_view', 'special'],
  ['jrc_contact_center_recordings_listen', 'special'],
  ['jrc_contact_center_recordings_download', 'special'],
  ['jrc_contact_center_recordings_share', 'special'],
  ['jrc_contact_center_quality_review', 'special'],
  ['jrc_contact_center_publish', 'pabx'],
  ['jrc_contact_center_approve', 'pabx'],
  ['jrc_contact_center_audit', 'pabx'],
  ['jrc_contact_center_configure', 'additional'],
  ['jrc_contact_center_administer', 'additional'],
]);
const modules = computed(() => [
  {
    key: 'call_center',
    label: t('JRC_CONTACT_CENTER.NAVIGATION.CALL_CENTER'),
    permissions: CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS,
  },
  {
    key: 'crm',
    label: t('JRC_CONTACT_CENTER.INBOX_360.MODULE_OVERVIEW.CRM'),
    permissions: CRM_CUSTOM_ROLE_PERMISSIONS,
  },
  {
    key: 'conversations',
    label: t('SIDEBAR.CONVERSATIONS'),
    permissions: CONVERSATION_PERMISSIONS,
  },
  {
    key: 'contacts',
    label: t('SIDEBAR.CONTACTS'),
    permissions: [CONTACT_PERMISSIONS],
  },
  {
    key: 'reports',
    label: t('SIDEBAR.REPORTS'),
    permissions: [REPORTS_PERMISSIONS],
  },
  {
    key: 'knowledge_base',
    label: t('SIDEBAR.HELP_CENTER.TITLE'),
    permissions: [PORTAL_PERMISSIONS],
  },
  {
    key: 'relationship',
    label: t('JRC_CONTACT_CENTER.INBOX_360.MODULE_OVERVIEW.RELATIONSHIP'),
    permissions: RELATIONSHIP_CUSTOM_ROLE_PERMISSIONS,
  },
  {
    key: 'service_desk',
    label: t('JRC_CONTACT_CENTER.INBOX_360.MODULE_OVERVIEW.SERVICE_DESK'),
    permissions: SERVICE_DESK_CUSTOM_ROLE_PERMISSIONS,
  },
  {
    key: 'projects',
    label: t('JRC_CONTACT_CENTER.INBOX_360.MODULE_OVERVIEW.PROJECTS'),
    permissions: PROJECT_CUSTOM_ROLE_PERMISSIONS,
  },
  {
    key: 'approvals',
    label: t('JRC_CONTACT_CENTER.ADMIN.CARDS.approvals.NAME'),
    permissions: APPROVAL_CUSTOM_ROLE_PERMISSIONS,
  },
]);
const labelFor = permission => {
  const label = props.permissionLabel(permission);
  return label === `CUSTOM_ROLE.PERMISSIONS.${permission.toUpperCase()}`
    ? permission
    : label;
};
const actionLabels = computed(() => ({
  view: t('JRC_CONTACT_CENTER_TEAMS.MATRIX.VIEW'),
  create: t('JRC_CONTACT_CENTER_TEAMS.MATRIX.CREATE'),
  edit: t('JRC_CONTACT_CENTER_TEAMS.MATRIX.EDIT'),
  delete: t('JRC_CONTACT_CENTER_TEAMS.MATRIX.DELETE'),
  export: t('JRC_CONTACT_CENTER_TEAMS.MATRIX.EXPORT'),
  approve: t('JRC_CONTACT_CENTER_TEAMS.MATRIX.APPROVE'),
  publish: t('JRC_CONTACT_CENTER_TEAMS.MATRIX.PUBLISH'),
  manage: t('JRC_CONTACT_CENTER_TEAMS.MATRIX.MANAGE'),
  other: t('JRC_CONTACT_CENTER_TEAMS.MATRIX.OTHER'),
}));
const matchesSearch = (permission, groupLabel) =>
  !searchTerm.value ||
  normalizeSearch(
    [
      groupLabel,
      labelFor(permission),
      permission,
      actionLabels.value[nativeRoleAction(permission)],
    ].join(' ')
  ).includes(searchTerm.value);
const moduleGroups = computed(() => {
  const permissions = props.permissions.filter(
    permission => !categoryByPermission.has(permission)
  );
  const groups = modules.value.map(module => ({
    ...module,
    permissions: permissions.filter(permission =>
      module.permissions.includes(permission)
    ),
  }));
  groups.push({
    key: 'other',
    label: t('CUSTOM_ROLE.FORM.PERMISSIONS.LABEL'),
    permissions: permissions.filter(
      permission =>
        !modules.value.some(module => module.permissions.includes(permission))
    ),
  });
  return groups
    .map(group => ({
      ...group,
      permissions: group.permissions.filter(permission =>
        matchesSearch(permission, group.label)
      ),
    }))
    .filter(group => group.permissions.length);
});
const categories = computed(() =>
  [
    { key: 'modules', label: t('CUSTOM_ROLE.PERMISSION_CATEGORIES.MODULES') },
    { key: 'special', label: t('CUSTOM_ROLE.PERMISSION_CATEGORIES.SPECIAL') },
    { key: 'pabx', label: t('JRC_CONTACT_CENTER.VISUAL.JRC_PABX') },
    {
      key: 'additional',
      label: t('CUSTOM_ROLE.PERMISSION_CATEGORIES.ADDITIONAL'),
    },
  ].map(category => ({
    ...category,
    groups:
      category.key === 'modules'
        ? moduleGroups.value
        : [
            {
              ...category,
              permissions: props.permissions.filter(
                permission =>
                  categoryByPermission.get(permission) === category.key &&
                  matchesSearch(permission, category.label)
              ),
            },
          ].filter(group => group.permissions.length),
  }))
);
const matrixRows = computed(() =>
  moduleGroups.value.map(group => ({
    ...group,
    rows: group.permissions.map(permission => ({
      permission,
      action: nativeRoleAction(permission),
    })),
  }))
);

const preservedPermissions = computed(() =>
  props.modelValue.filter(permission => !props.permissions.includes(permission))
);
const navigate = (event, index) => {
  const last = categories.value.length - 1;
  const next = {
    ArrowRight: (index + 1) % categories.value.length,
    ArrowLeft: (index + last) % categories.value.length,
    Home: 0,
    End: last,
  }[event.key];
  if (next === undefined) return;
  event.preventDefault();
  selected.value = categories.value[next].key;
  event.currentTarget.parentElement
    .querySelectorAll('[role="tab"]')
    [next]?.focus();
};
</script>

<template>
  <div class="my-3 min-w-0 space-y-3" data-native-role-permissions>
    <div
      role="tablist"
      :aria-label="t('CUSTOM_ROLE.FORM.PERMISSIONS.LABEL')"
      class="flex min-w-0 flex-wrap gap-2"
    >
      <button
        v-for="(category, index) in categories"
        :id="`${id}-${category.key}`"
        :key="category.key"
        type="button"
        role="tab"
        :aria-selected="selected === category.key"
        :aria-controls="`${id}-${category.key}-panel`"
        :tabindex="selected === category.key ? 0 : -1"
        :data-role-category="category.key"
        class="min-w-0 flex-1 basis-36 rounded-lg border border-n-blue-6 px-3 py-2 text-sm font-medium focus-visible:ring-2 focus-visible:ring-n-blue-7"
        :class="
          selected === category.key
            ? 'bg-n-brand text-white'
            : 'bg-n-blue-2 text-n-blue-11'
        "
        @click="selected = category.key"
        @keydown="navigate($event, index)"
      >
        {{ category.label }}
      </button>
    </div>
    <Input
      :id="`${id}-permission-search`"
      v-model="permissionSearch"
      type="search"
      :label="t('JRC_CONTACT_CENTER_TEAMS.MATRIX.SEARCH')"
      :placeholder="t('JRC_CONTACT_CENTER_TEAMS.MATRIX.SEARCH_PLACEHOLDER')"
      maxlength="120"
      @keydown.enter.prevent.stop
    />
    <div
      v-for="category in categories"
      v-show="selected === category.key"
      :id="`${id}-${category.key}-panel`"
      :key="category.key"
      role="tabpanel"
      tabindex="0"
      :aria-labelledby="`${id}-${category.key}`"
      :data-role-category-panel="category.key"
      class="grid min-w-0 gap-3 rounded-lg border border-n-weak p-3 focus-visible:ring-2 focus-visible:ring-n-blue-7"
      :class="category.key === 'modules' ? '' : 'max-h-96 overflow-y-auto'"
    >
      <template v-if="category.key === 'modules' && matrixRows.length">
        <p class="text-sm text-n-slate-11">
          {{ t('JRC_CONTACT_CENTER_TEAMS.MATRIX.HELP') }}
        </p>
        <div
          class="max-h-96 min-w-0 overflow-auto"
          tabindex="0"
          role="region"
          data-native-role-matrix-scroll
          :aria-label="t('JRC_CONTACT_CENTER_TEAMS.MATRIX.TITLE')"
        >
          <table
            class="w-full min-w-[64rem] border-collapse text-left text-sm"
            data-native-role-matrix
          >
            <caption class="sr-only">
              {{
                t('JRC_CONTACT_CENTER_TEAMS.MATRIX.TITLE')
              }}
            </caption>
            <thead class="sticky top-0 z-20">
              <tr class="bg-n-blue-2 text-n-slate-12">
                <th
                  scope="col"
                  class="sticky left-0 z-30 min-w-64 border border-n-weak bg-n-blue-2 p-3"
                >
                  {{ t('JRC_CONTACT_CENTER_TEAMS.MATRIX.MODULE') }}
                </th>
                <th
                  v-for="action in nativeRoleActions"
                  :key="action"
                  scope="col"
                  class="min-w-28 border border-n-weak p-3"
                >
                  {{ actionLabels[action] }}
                </th>
              </tr>
            </thead>
            <tbody
              v-for="group in matrixRows"
              :key="group.key"
              :data-role-module="group.key"
            >
              <tr class="bg-n-solid-2">
                <th
                  scope="rowgroup"
                  :colspan="nativeRoleActions.length + 1"
                  class="border border-n-weak p-3 font-semibold text-n-slate-12"
                >
                  {{ group.label }}
                </th>
              </tr>
              <tr
                v-for="entry in group.rows"
                :key="entry.permission"
                :data-native-role-permission="entry.permission"
                :data-native-role-operation="entry.action"
                class="align-top"
              >
                <th
                  scope="row"
                  class="sticky left-0 z-10 min-w-64 border border-n-weak bg-n-solid-1 p-3 font-normal text-n-slate-12"
                >
                  {{ labelFor(entry.permission) }}
                </th>
                <td
                  v-for="action in nativeRoleActions"
                  :key="action"
                  class="border border-n-weak p-3"
                  :data-role-action="action"
                >
                  <div
                    v-if="action === entry.action"
                    class="relative flex min-w-0 items-start gap-2"
                  >
                    <input
                      :id="entry.permission"
                      v-model="selectedPermissions"
                      :disabled="readOnly"
                      type="checkbox"
                      :value="entry.permission"
                      name="permissions"
                      class="mt-1 shrink-0"
                    />
                    <label :for="entry.permission" class="sr-only">
                      {{ labelFor(entry.permission) }}
                    </label>
                  </div>
                  <span
                    v-else
                    class="text-n-slate-10"
                    :aria-label="
                      t('JRC_CONTACT_CENTER_TEAMS.MATRIX.UNAVAILABLE')
                    "
                  >
                    {{ t('JRC_CONTACT_CENTER_TEAMS.MATRIX.UNAVAILABLE_MARK') }}
                  </span>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </template>
      <fieldset
        v-for="group in category.key === 'modules' ? [] : category.groups"
        :key="group.key"
        :data-role-module="group.key"
        class="min-w-0 rounded-lg border border-n-weak p-3"
      >
        <legend class="px-1 text-sm font-semibold text-n-slate-12">
          {{ group.label }}
        </legend>
        <div class="space-y-2.5">
          <div
            v-for="permission in group.permissions"
            :key="permission"
            class="flex min-w-0 items-start gap-2"
          >
            <input
              :id="permission"
              v-model="selectedPermissions"
              :disabled="readOnly"
              type="checkbox"
              :value="permission"
              name="permissions"
              class="mt-1 shrink-0"
            />
            <label
              :for="permission"
              class="min-w-0 break-words text-sm font-normal text-n-slate-12"
            >
              {{ labelFor(permission) }}
            </label>
          </div>
        </div>
      </fieldset>
      <p
        v-if="!category.groups.length"
        role="status"
        class="text-sm text-n-slate-11"
        data-role-search-empty
      >
        {{
          searchTerm
            ? t('JRC_CONTACT_CENTER_TEAMS.MATRIX.NO_SEARCH_RESULTS')
            : t('CUSTOM_ROLE.PERMISSION_CATEGORIES.EMPTY')
        }}
      </p>
    </div>
    <section
      v-if="preservedPermissions.length"
      class="rounded-lg border border-n-weak p-3 text-sm text-n-slate-12"
      data-preserved-role-permissions
    >
      <h3 class="text-sm font-semibold">
        {{ t('CUSTOM_ROLE.PERMISSION_CATEGORIES.PRESERVED') }}
      </h3>
      <p class="text-n-slate-11">
        {{ t('CUSTOM_ROLE.PERMISSION_CATEGORIES.PRESERVED_HELP') }}
      </p>
      <ul class="mb-0 list-inside list-disc">
        <li
          v-for="permission in preservedPermissions"
          :key="permission"
          class="break-words"
        >
          {{ labelFor(permission) }}
        </li>
      </ul>
    </section>
  </div>
</template>
