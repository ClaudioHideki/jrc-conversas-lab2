<script setup>
import { ref, reactive, computed, onMounted, watch } from 'vue';
import { useStore } from 'dashboard/composables/store';
import { useI18n } from 'vue-i18n';
import { useVuelidate } from '@vuelidate/core';
import { required, minLength } from '@vuelidate/validators';
import { useAlert } from 'dashboard/composables';
import {
  AVAILABLE_CUSTOM_ROLE_PERMISSIONS,
  CRM_CUSTOM_ROLE_PERMISSIONS,
  MANAGE_ALL_CONVERSATION_PERMISSIONS,
  CONVERSATION_UNASSIGNED_PERMISSIONS,
  CONVERSATION_PARTICIPATING_PERMISSIONS,
} from 'dashboard/constants/permissions.js';

import { SERVICE_DESK_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/serviceDeskPermissions';
import { RELATIONSHIP_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/relationshipPermissions';
import { CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/contactCenterPermissions';
import { PROJECT_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/projectPermissions';
import { APPROVAL_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/approvalPermissions';
import { FEATURE_FLAGS } from 'dashboard/featureFlags';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  mode: {
    type: String,
    default: 'add',
    validator: value => ['add', 'edit'].includes(value),
  },
  saveErrorMessage: { type: String, default: '' },
  reviewLabels: { type: Object, default: null },
  revisionMessages: { type: Object, default: null },
  loadLatestRole: { type: Function, default: null },
  selectedRole: {
    type: Object,
    default: () => ({}),
  },
});

const emit = defineEmits(['close']);

const store = useStore();
const { t } = useI18n();
const showCrmPermissions = computed(
  () =>
    store.getters['accounts/isFeatureEnabledonAccount']?.(
      store.getters.getCurrentAccountId,
      FEATURE_FLAGS.JRC_CRM
    ) === true
);
const showServiceDeskPermissions = computed(
  () =>
    store.getters['accounts/isFeatureEnabledonAccount']?.(
      store.getters.getCurrentAccountId,
      FEATURE_FLAGS.JRC_SERVICE_DESK
    ) === true
);
const showProjectPermissions = computed(
  () =>
    store.getters['accounts/isFeatureEnabledonAccount']?.(
      store.getters.getCurrentAccountId,
      'jrc_projects'
    ) === true
);
const showRelationshipPermissions = computed(
  () =>
    store.getters['accounts/isFeatureEnabledonAccount']?.(
      store.getters.getCurrentAccountId,
      FEATURE_FLAGS.JRC_RELATIONSHIP
    ) === true
);
const showContactCenterPermissions = computed(
  () =>
    store.getters['accounts/isFeatureEnabledonAccount']?.(
      store.getters.getCurrentAccountId,
      FEATURE_FLAGS.JRC_CONTACT_CENTER
    ) === true
);
const showApprovalPermissions = computed(
  () =>
    store.getters['accounts/isFeatureEnabledonAccount']?.(
      store.getters.getCurrentAccountId,
      'jrc_approvals'
    ) === true
);
const visiblePermissions = computed(() => [
  ...AVAILABLE_CUSTOM_ROLE_PERMISSIONS,
  ...(showCrmPermissions.value ? CRM_CUSTOM_ROLE_PERMISSIONS : []),
  ...(showRelationshipPermissions.value
    ? RELATIONSHIP_CUSTOM_ROLE_PERMISSIONS
    : []),
  ...(showContactCenterPermissions.value
    ? CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS
    : []),
  ...(showServiceDeskPermissions.value
    ? SERVICE_DESK_CUSTOM_ROLE_PERMISSIONS
    : []),
  ...(showProjectPermissions.value ? PROJECT_CUSTOM_ROLE_PERMISSIONS : []),
  ...(showApprovalPermissions.value ? APPROVAL_CUSTOM_ROLE_PERMISSIONS : []),
]);
// Existing selections are preserved when the feature is off. No automatic dependency grants.

const name = ref('');
const description = ref('');
const selectedPermissions = ref([]);
const updatePermissions = value => {
  selectedPermissions.value = value;
};
const reviewing = ref(false);
const revision = ref(props.selectedRole.revision);
const revisionConflict = ref(false);
const latestRole = ref(null);
const loadingLatest = ref(false);
const revisionRequired = computed(
  () => props.mode === 'edit' && Boolean(props.revisionMessages)
);
const revisionMissing = computed(
  () => revisionRequired.value && !revision.value
);
const permissionChanges = computed(() => {
  const previous =
    latestRole.value?.permissions || props.selectedRole.permissions || [];
  return {
    added: selectedPermissions.value.filter(value => !previous.includes(value)),
    removed: previous.filter(
      value => !selectedPermissions.value.includes(value)
    ),
  };
});
watch(
  [name, description, selectedPermissions],
  () => {
    reviewing.value = false;
  },
  { deep: true, flush: 'sync' }
);

const nameInput = ref(null);

const addCustomRole = reactive({
  showLoading: false,
  message: '',
});

const rules = computed(() => ({
  name: { required, minLength: minLength(2) },
  description: { required },
  selectedPermissions: { required, minLength: minLength(1) },
}));

const v$ = useVuelidate(rules, { name, description, selectedPermissions });

const resetForm = () => {
  name.value = '';
  description.value = '';
  selectedPermissions.value = [];
  v$.value.$reset();
};

const populateEditForm = () => {
  name.value = props.selectedRole.name || '';
  description.value = props.selectedRole.description || '';
  selectedPermissions.value = props.selectedRole.permissions || [];
};

watch(
  selectedPermissions,
  (newValue, oldValue) => {
    // Check if manage all conversation permission is added or removed
    const hasAddedManageAllConversation =
      newValue.includes(MANAGE_ALL_CONVERSATION_PERMISSIONS) &&
      !oldValue.includes(MANAGE_ALL_CONVERSATION_PERMISSIONS);
    const hasRemovedManageAllConversation =
      oldValue.includes(MANAGE_ALL_CONVERSATION_PERMISSIONS) &&
      !newValue.includes(MANAGE_ALL_CONVERSATION_PERMISSIONS);

    if (hasAddedManageAllConversation) {
      // If manage all conversation permission is added,
      // then add unassigned and participating permissions automatically
      selectedPermissions.value = [
        ...new Set([
          ...selectedPermissions.value,
          CONVERSATION_UNASSIGNED_PERMISSIONS,
          CONVERSATION_PARTICIPATING_PERMISSIONS,
        ]),
      ];
    } else if (hasRemovedManageAllConversation) {
      // If manage all conversation permission is removed,
      // then only remove manage all conversation permission
      selectedPermissions.value = selectedPermissions.value.filter(
        p => p !== MANAGE_ALL_CONVERSATION_PERMISSIONS
      );
    }
  },
  { deep: true }
);

onMounted(() => {
  if (props.mode === 'edit') {
    populateEditForm();
  }
  // Focus the name input when mounted
  nameInput.value?.focus();
});

const getTranslationKey = base => {
  return props.mode === 'edit'
    ? `CUSTOM_ROLE.EDIT.${base}`
    : `CUSTOM_ROLE.ADD.${base}`;
};

const permissionLabel = permission =>
  t(`CUSTOM_ROLE.PERMISSIONS.${permission.toUpperCase()}`);

const modalTitle = computed(() => t(getTranslationKey('TITLE')));
const modalDescription = computed(() => t(getTranslationKey('DESC')));
const submitButtonText = computed(() => t(getTranslationKey('SUBMIT')));
const primaryButtonText = computed(() => {
  if (!props.reviewLabels) return submitButtonText.value;
  return reviewing.value
    ? props.reviewLabels.confirm
    : props.reviewLabels.review;
});

const refreshRevision = async () => {
  loadingLatest.value = true;
  try {
    const response = await props.loadLatestRole();
    latestRole.value = response.data;
    revision.value = response.data.revision;
    revisionConflict.value = false;
    reviewing.value = false;
  } catch {
    useAlert(props.revisionMessages.loadError);
  } finally {
    loadingLatest.value = false;
  }
};

const handleCustomRole = async () => {
  v$.value.$touch();
  if (
    v$.value.$invalid ||
    revisionMissing.value ||
    revisionConflict.value ||
    loadingLatest.value
  )
    return;
  if (props.reviewLabels && !reviewing.value) {
    reviewing.value = true;
    return;
  }

  addCustomRole.showLoading = true;
  try {
    const roleData = {
      name: name.value,
      description: description.value,
      permissions: selectedPermissions.value,
    };

    if (props.mode === 'edit') {
      await store.dispatch('customRole/updateCustomRole', {
        id: props.selectedRole.id,
        ...roleData,
        ...(revisionRequired.value
          ? { expected_revision: revision.value }
          : {}),
      });
      useAlert(t('CUSTOM_ROLE.EDIT.API.SUCCESS_MESSAGE'));
    } else {
      await store.dispatch('customRole/createCustomRole', roleData);
      useAlert(t('CUSTOM_ROLE.ADD.API.SUCCESS_MESSAGE'));
    }

    resetForm();
    emit('close');
  } catch (error) {
    if (props.revisionMessages && error?.message === 'stale_role_revision') {
      revisionConflict.value = true;
      reviewing.value = false;
      useAlert(props.revisionMessages.conflict);
      return;
    }
    const errorMessage =
      props.saveErrorMessage ||
      error?.message ||
      t(`CUSTOM_ROLE.FORM.API.ERROR_MESSAGE`);
    useAlert(errorMessage);
  } finally {
    addCustomRole.showLoading = false;
  }
};

const isSubmitDisabled = computed(
  () =>
    v$.value.$invalid ||
    addCustomRole.showLoading ||
    revisionMissing.value ||
    revisionConflict.value ||
    loadingLatest.value
);
</script>

<template>
  <div class="flex flex-col h-auto overflow-auto">
    <woot-modal-header
      :header-title="modalTitle"
      :header-content="modalDescription"
    />
    <form class="flex flex-col w-full" @submit.prevent="handleCustomRole">
      <div class="w-full">
        <label :class="{ error: v$.name.$error }">
          {{ $t('CUSTOM_ROLE.FORM.NAME.LABEL') }}
          <input
            ref="nameInput"
            v-model.trim="name"
            type="text"
            :placeholder="$t('CUSTOM_ROLE.FORM.NAME.PLACEHOLDER')"
            @blur="v$.name.$touch"
          />
        </label>
      </div>

      <div class="w-full">
        <label :class="{ error: v$.description.$error }">
          {{ $t('CUSTOM_ROLE.FORM.DESCRIPTION.LABEL') }}

          <textarea
            v-model="description"
            :rows="3"
            :placeholder="$t('CUSTOM_ROLE.FORM.DESCRIPTION.PLACEHOLDER')"
            @blur="v$.description.$touch"
          />
        </label>
      </div>

      <div class="w-full">
        <label :class="{ 'text-n-ruby-9': v$.selectedPermissions.$error }">
          {{ $t('CUSTOM_ROLE.FORM.PERMISSIONS.LABEL') }}
        </label>
        <p
          v-if="showServiceDeskPermissions"
          class="text-xs text-n-slate-11 mt-2"
        >
          {{ t('JRC_SERVICE_DESK.NATIVE.role_help') }}
        </p>
        <slot
          name="permissions"
          :permissions="visiblePermissions"
          :selected-permissions="selectedPermissions"
          :update-permissions="updatePermissions"
          :permission-label="permissionLabel"
        >
          <div class="flex flex-col gap-2.5 mb-4 mt-2">
            <div
              v-for="permission in visiblePermissions"
              :key="permission"
              class="flex items-center"
            >
              <input
                :id="permission"
                v-model="selectedPermissions"
                type="checkbox"
                :value="permission"
                name="permissions"
                class="ltr:mr-2 rtl:ml-2"
              />
              <label :for="permission" class="text-sm font-normal">
                {{ permissionLabel(permission) }}
              </label>
            </div>
          </div>
        </slot>
      </div>

      <section
        v-if="revisionMissing || revisionConflict"
        class="mb-4 rounded-lg border border-n-ruby-6 bg-n-ruby-2 p-3 text-sm text-n-ruby-11"
        role="alert"
        data-role-conflict
      >
        <p>
          {{
            revisionMissing
              ? revisionMessages.missing
              : revisionMessages.conflict
          }}
        </p>
        <Button
          v-if="revisionConflict && loadLatestRole"
          class="mt-3"
          type="button"
          :label="revisionMessages.reload"
          :is-loading="loadingLatest"
          :disabled="loadingLatest"
          @click="refreshRevision"
        />
      </section>
      <section
        v-if="latestRole"
        class="mb-4 rounded-lg border border-n-slate-6 p-3 text-sm text-n-slate-12"
        data-role-latest
      >
        <h3 class="font-semibold">{{ revisionMessages.latest }}</h3>
        <p class="break-words">{{ latestRole.name }}</p>
        <p class="whitespace-pre-wrap break-words">
          {{ latestRole.description }}
        </p>
        <ul class="list-inside list-disc">
          <li v-for="permission in latestRole.permissions" :key="permission">
            {{ permissionLabel(permission) }}
          </li>
        </ul>
      </section>
      <section
        v-if="reviewing && reviewLabels"
        class="mb-4 rounded-lg border border-n-blue-6 bg-n-blue-2 p-3 text-sm text-n-slate-12"
        data-role-review
      >
        <h3 class="font-semibold">{{ reviewLabels.title }}</h3>
        <p>{{ name }}</p>
        <p class="whitespace-pre-wrap break-words">{{ description }}</p>
        <template v-for="kind in ['added', 'removed']" :key="kind">
          <p class="mt-2 font-semibold">{{ reviewLabels[kind] }}</p>
          <ul
            v-if="permissionChanges[kind].length"
            class="list-inside list-disc"
          >
            <li v-for="permission in permissionChanges[kind]" :key="permission">
              {{ permissionLabel(permission) }}
            </li>
          </ul>
          <p v-else>{{ reviewLabels.unchanged }}</p>
        </template>
      </section>
      <div class="flex flex-row justify-end w-full gap-2 px-0 py-2">
        <Button
          faded
          slate
          type="reset"
          :label="$t('CUSTOM_ROLE.FORM.CANCEL_BUTTON_TEXT')"
          @click.prevent="emit('close')"
        />
        <Button
          type="submit"
          :label="primaryButtonText"
          :disabled="isSubmitDisabled"
          :is-loading="addCustomRole.showLoading"
        />
      </div>
    </form>
  </div>
</template>
