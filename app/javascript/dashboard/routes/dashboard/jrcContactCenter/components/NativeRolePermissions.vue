<script setup>
import { computed, ref, useId } from 'vue';
import { useI18n } from 'vue-i18n';
import {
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

const props = defineProps({
  permissions: { type: Array, required: true },
  modelValue: { type: Array, required: true },
  permissionLabel: { type: Function, required: true },
});
const emit = defineEmits(['update:modelValue']);
const { t } = useI18n();
const id = useId();
const selected = ref('modules');
const selectedPermissions = computed({
  get: () => props.modelValue,
  set: value => emit('update:modelValue', value),
});

// Categories only organize the native catalog. They never add or imply grants.
const categoryByPermission = new Map([
  ['jrc_contact_center_monitor', 'special'],
  ['jrc_contact_center_recordings_view', 'special'],
  ['jrc_contact_center_recordings_listen', 'special'],
  ['jrc_contact_center_recordings_download', 'special'],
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
  return groups.filter(group => group.permissions.length);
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
                  categoryByPermission.get(permission) === category.key
              ),
            },
          ].filter(group => group.permissions.length),
  }))
);
const preservedPermissions = computed(() =>
  props.modelValue.filter(permission => !props.permissions.includes(permission))
);
const labelFor = permission => {
  const label = props.permissionLabel(permission);
  return label === `CUSTOM_ROLE.PERMISSIONS.${permission.toUpperCase()}`
    ? permission
    : label;
};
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
    <div
      v-for="category in categories"
      v-show="selected === category.key"
      :id="`${id}-${category.key}-panel`"
      :key="category.key"
      role="tabpanel"
      tabindex="0"
      :aria-labelledby="`${id}-${category.key}`"
      :data-role-category-panel="category.key"
      class="grid max-h-96 min-w-0 gap-3 overflow-y-auto rounded-lg border border-n-weak p-3 focus-visible:ring-2 focus-visible:ring-n-blue-7"
      :class="{ 'md:grid-cols-2': category.key === 'modules' }"
    >
      <fieldset
        v-for="group in category.groups"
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
      <p v-if="!category.groups.length" class="text-sm text-n-slate-11">
        {{ t('CUSTOM_ROLE.PERMISSION_CATEGORIES.EMPTY') }}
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
