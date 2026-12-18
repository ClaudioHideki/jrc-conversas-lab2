import { mount, flushPromises, enableAutoUnmount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import { ref } from 'vue';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import roleLocale from 'dashboard/i18n/locale/en/customRole.json';
import portugueseRoleLocale from 'dashboard/i18n/locale/pt_BR/customRole.json';
import portugueseSettingsLocale from 'dashboard/i18n/locale/pt_BR/settings.json';
import settingsLocale from 'dashboard/i18n/locale/en/settings.json';
import serviceDeskLocale from 'dashboard/i18n/locale/en/jrcServiceDesk.json';
import contactCenterLocale from 'dashboard/i18n/locale/en/jrcContactCenter.json';
import teamsLocale from 'dashboard/i18n/locale/en/jrcContactCenterTeams.json';
import { CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/contactCenterPermissions';
import { AVAILABLE_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/permissions';
import { SERVICE_DESK_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/serviceDeskPermissions';
import { RELATIONSHIP_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/relationshipPermissions';
import { PROJECT_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/projectPermissions';
import { APPROVAL_CUSTOM_ROLE_PERMISSIONS } from 'dashboard/constants/approvalPermissions';
import NativeRoleEditor from './NativeRoleEditor.vue';
import NativeRolePermissions from './NativeRolePermissions.vue';
import CustomRoleModal from 'dashboard/routes/dashboard/settings/customRoles/component/CustomRoleModal.vue';
import CustomRoleAPI from 'dashboard/api/customRole';
import { useAlert } from 'dashboard/composables';

const { store } = vi.hoisted(() => ({
  store: { getters: {}, dispatch: vi.fn(), commit: vi.fn() },
}));
vi.mock('dashboard/composables/store', () => ({ useStore: () => store }));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/api/customRole', () => ({ default: { show: vi.fn() } }));
enableAutoUnmount(afterEach);

const features = ref([]);
const role = Object.freeze({
  id: 7,
  name: 'Synthetic role',
  description: 'Original role description',
  permissions: Object.freeze(['jrc_contact_center_view']),
  revision: 'original-role-revision',
});
const global = {
  plugins: [
    createI18n({
      legacy: false,
      locale: 'en',
      messages: {
        en: {
          ...roleLocale,
          ...settingsLocale,
          ...serviceDeskLocale,
          ...contactCenterLocale,
          ...teamsLocale,
        },
      },
    }),
  ],
  stubs: {
    WootModalHeader: true,
    Button: {
      props: ['label', 'disabled', 'type'],
      template:
        '<button :type="type" :disabled="disabled">{{ label }}</button>',
    },
  },
};
const mountEditor = (selectedRole = role) =>
  mount(NativeRoleEditor, {
    props: { roles: selectedRole ? [selectedRole] : [], selectedRole },
    global,
    attachTo: document.body,
  });

beforeEach(() => {
  vi.clearAllMocks();
  store.dispatch.mockResolvedValue({});
  features.value = ['jrc_contact_center'];
  store.getters = {
    getCurrentAccountId: 1,
    'accounts/isFeatureEnabledonAccount': (_, flag) =>
      features.value.includes(flag),
    'customRole/getUIFlags': {},
  };
});

describe('native Call Center role categories', () => {
  it('offers only the registered CRM aggregate right when its feature is enabled, without implied grants', async () => {
    const wrapper = mountEditor();
    await flushPromises();
    expect(wrapper.find('#jrc_crm').exists()).toBe(false);
    features.value = ['jrc_contact_center', 'jrc_crm'];
    await flushPromises();
    const row = wrapper.get('[data-role-module="crm"]');
    expect(row.get('[data-role-action="other"] #jrc_crm').element.checked).toBe(
      false
    );
    expect(row.text()).toContain('CRM comercial');
    expect(wrapper.findAll('#jrc_crm')).toHaveLength(1);
    ['view', 'create', 'edit', 'delete'].forEach(action => {
      expect(wrapper.find(`#jrc_crm_${action}`).exists()).toBe(false);
    });
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('requires explicit selection and native review before saving the existing CRM right', async () => {
    features.value = ['jrc_contact_center', 'jrc_crm'];
    const wrapper = mountEditor();
    await flushPromises();
    await wrapper.get('#jrc_crm').setValue(true);
    expect(store.dispatch).not.toHaveBeenCalled();
    await wrapper.get('form').trigger('submit');
    expect(wrapper.get('[data-role-review]').text()).toContain('CRM comercial');
    expect(store.dispatch).not.toHaveBeenCalled();
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(store.dispatch).toHaveBeenCalledExactlyOnceWith(
      'customRole/updateCustomRole',
      {
        id: role.id,
        name: role.name,
        description: role.description,
        permissions: ['jrc_contact_center_view', 'jrc_crm'],
        expected_revision: role.revision,
      }
    );
    expect(role.permissions).toEqual(['jrc_contact_center_view']);
  });

  it('preserves a stored CRM grant when its feature is disabled without making it selectable', async () => {
    const selectedRole = Object.freeze({
      ...role,
      permissions: Object.freeze(['jrc_contact_center_view', 'jrc_crm']),
    });
    const wrapper = mountEditor(selectedRole);
    await flushPromises();
    expect(wrapper.find('#jrc_crm').exists()).toBe(false);
    await wrapper.get('form').trigger('submit');
    expect(store.dispatch).not.toHaveBeenCalled();
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(store.dispatch).toHaveBeenCalledExactlyOnceWith(
      'customRole/updateCustomRole',
      {
        id: role.id,
        name: role.name,
        description: role.description,
        permissions: ['jrc_contact_center_view', 'jrc_crm'],
        expected_revision: role.revision,
      }
    );
    expect(selectedRole.permissions).toEqual([
      'jrc_contact_center_view',
      'jrc_crm',
    ]);
  });

  it('maps native operations to a matrix without turning aggregate management into separate grants', async () => {
    features.value = ['jrc_contact_center', 'jrc_service_desk', 'jrc_projects'];
    const wrapper = mountEditor();
    await flushPromises();
    const row = wrapper.get('[data-role-module="service_desk"]');
    expect(
      row
        .get('[data-role-action="create"] #jrc_service_desk_tickets_create')
        .exists()
    ).toBe(true);
    expect(
      row
        .get('[data-role-action="edit"] #jrc_service_desk_tickets_edit')
        .exists()
    ).toBe(true);
    expect(
      row
        .get('[data-role-action="manage"] #jrc_service_desk_queues_manage')
        .exists()
    ).toBe(true);
    expect(row.findAll('[data-role-action="delete"] input')).toHaveLength(0);
    const permissionRows = wrapper.findAll('[data-native-role-permission]');
    expect(permissionRows.length).toBeGreaterThan(0);
    permissionRows.forEach(permissionRow => {
      const permission = permissionRow.attributes(
        'data-native-role-permission'
      );
      const operation = permissionRow.attributes('data-native-role-operation');
      expect(permissionRow.findAll('input[name="permissions"]')).toHaveLength(
        1
      );
      expect(
        permissionRow.get(`[data-role-action="${operation}"] input`).element
          .value
      ).toBe(permission);
      expect(permissionRow.get('th[scope="row"]').text()).toBe(
        wrapper.get(`label[for="${permission}"]`).text()
      );
      const label = permissionRow.get(`label[for="${permission}"]`);
      expect(label.classes()).toContain('sr-only');
      expect(label.element.parentElement.classList.contains('relative')).toBe(
        true
      );
    });
    expect(wrapper.find('#jrc_contact_center_delete').exists()).toBe(false);
    expect(wrapper.find('#jrc_contact_center_create').exists()).toBe(false);
    expect(
      wrapper
        .get('[data-role-action="edit"] #jrc_projects_task_update')
        .exists()
    ).toBe(true);
    expect(
      wrapper
        .get('[data-role-action="edit"] #jrc_projects_project_update')
        .exists()
    ).toBe(true);
    await row.get('#jrc_service_desk_queues_manage').setValue(true);
    expect(row.get('#jrc_service_desk_tickets_create').element.checked).toBe(
      false
    );
    expect(row.get('#jrc_service_desk_tickets_edit').element.checked).toBe(
      false
    );
    expect(store.dispatch).not.toHaveBeenCalled();
  });
  it('organizes each existing Call Center right exactly once without granting any category', async () => {
    const wrapper = mountEditor();
    await flushPromises();
    expect(wrapper.findAll('[role="tab"]').map(tab => tab.text())).toEqual([
      'Permissões por módulo',
      'Acesso especial',
      'JRC PABX',
      'Configurações adicionais',
    ]);
    const expected = {
      modules: ['view', 'operate', 'supervise', 'reports'],
      special: [
        'monitor',
        'recordings_view',
        'recordings_listen',
        'recordings_download',
        'recordings_share',
        'quality_review',
      ],
      pabx: ['publish', 'approve', 'audit'],
      additional: ['configure', 'administer'],
    };
    Object.entries(expected).forEach(([key, permissions]) => {
      const panel = wrapper.get(`[data-role-category-panel="${key}"]`);
      expect(
        panel
          .findAll('input[id^="jrc_contact_center_"]')
          .map(input => input.attributes('value'))
      ).toEqual(
        permissions.map(permission => `jrc_contact_center_${permission}`)
      );
      expect(panel.isVisible()).toBe(key === 'modules');
    });
    expect(wrapper.findAll('input[type="checkbox"]:checked')).toHaveLength(1);
    expect(wrapper.findAll('input[id^="jrc_contact_center_"]')).toHaveLength(
      CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS.length
    );
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('preserves the complete draft across all categories and saves only after the native review', async () => {
    const wrapper = mountEditor();
    await flushPromises();
    await wrapper.get('input[type="text"]').setValue('Retained draft');
    await wrapper.get('textarea').setValue('Retained description');
    await wrapper.get('[data-role-category="special"]').trigger('click');
    await wrapper.get('#jrc_contact_center_recordings_listen').setValue(true);
    await wrapper.get('[data-role-category="pabx"]').trigger('click');
    await wrapper.get('#jrc_contact_center_publish').setValue(true);
    await wrapper.get('[data-role-category="additional"]').trigger('click');
    await wrapper.get('#jrc_contact_center_configure').setValue(true);
    await wrapper.get('[data-role-category="modules"]').trigger('click');
    expect(wrapper.get('input[type="text"]').element.value).toBe(
      'Retained draft'
    );
    expect(wrapper.get('textarea').element.value).toBe('Retained description');
    expect(wrapper.get('#jrc_contact_center_view').element.checked).toBe(true);
    expect(store.dispatch).not.toHaveBeenCalled();
    await wrapper.get('form').trigger('submit');
    expect(wrapper.get('[data-role-review]').text()).toContain(
      'Retained draft'
    );
    expect(wrapper.get('[data-role-review]').text()).toContain(
      'ouvir gravações'
    );
    expect(store.dispatch).not.toHaveBeenCalled();
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(store.dispatch).toHaveBeenCalledExactlyOnceWith(
      'customRole/updateCustomRole',
      {
        id: role.id,
        name: 'Retained draft',
        description: 'Retained description',
        permissions: [
          'jrc_contact_center_view',
          'jrc_contact_center_recordings_listen',
          'jrc_contact_center_publish',
          'jrc_contact_center_configure',
        ],
        expected_revision: role.revision,
      }
    );
    expect(role.permissions).toEqual(['jrc_contact_center_view']);
  });

  it('keeps recording listen, download, monitoring and quality review independent', async () => {
    const wrapper = mountEditor();
    await flushPromises();
    await wrapper.get('[data-role-category="special"]').trigger('click');
    await wrapper.get('#jrc_contact_center_recordings_listen').setValue(true);
    expect(
      wrapper.get('#jrc_contact_center_recordings_view').element.checked
    ).toBe(false);
    expect(
      wrapper.get('#jrc_contact_center_recordings_download').element.checked
    ).toBe(false);
    expect(wrapper.get('#jrc_contact_center_monitor').element.checked).toBe(
      false
    );
    expect(
      wrapper.get('#jrc_contact_center_quality_review').element.checked
    ).toBe(false);
    await wrapper.get('[data-role-category="pabx"]').trigger('click');
    expect(wrapper.get('#jrc_contact_center_publish').element.checked).toBe(
      false
    );
    await wrapper.get('[data-role-category="special"]').trigger('click');
    expect(
      wrapper.get('#jrc_contact_center_recordings_listen').element.checked
    ).toBe(true);
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('preserves native conversation dependencies without extending them to Call Center rights', async () => {
    const wrapper = mountEditor();
    await flushPromises();
    await wrapper.get('#conversation_manage').setValue(true);
    expect(wrapper.get('#conversation_unassigned_manage').element.checked).toBe(
      true
    );
    expect(
      wrapper.get('#conversation_participating_manage').element.checked
    ).toBe(true);
    await wrapper.get('[data-role-category="additional"]').trigger('click');
    await wrapper.get('#jrc_contact_center_administer').setValue(true);
    await wrapper.get('[data-role-category="modules"]').trigger('click');
    await wrapper.get('#conversation_manage').setValue(false);
    expect(wrapper.get('#conversation_unassigned_manage').element.checked).toBe(
      true
    );
    expect(
      wrapper.get('#conversation_participating_manage').element.checked
    ).toBe(true);
    expect(wrapper.get('#jrc_contact_center_configure').element.checked).toBe(
      false
    );
    expect(wrapper.get('#jrc_contact_center_publish').element.checked).toBe(
      false
    );
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('retains a denied publication draft and never treats a selected tab as approval', async () => {
    store.dispatch.mockRejectedValueOnce(new Error('Unauthorized grant'));
    const wrapper = mountEditor();
    await flushPromises();
    await wrapper.get('[data-role-category="pabx"]').trigger('click');
    await wrapper.get('#jrc_contact_center_publish').setValue(true);
    await wrapper.get('form').trigger('submit');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(wrapper.emitted('close')).toBeUndefined();
    expect(useAlert).toHaveBeenLastCalledWith(
      contactCenterLocale.JRC_CONTACT_CENTER.ADMIN.SAVE_ERROR
    );
    await wrapper.get('[data-role-category="modules"]').trigger('click');
    await wrapper.get('[data-role-category="pabx"]').trigger('click');
    expect(wrapper.get('#jrc_contact_center_publish').element.checked).toBe(
      true
    );
    expect(wrapper.get('input[type="text"]').element.value).toBe(role.name);
    expect(store.dispatch).toHaveBeenCalledTimes(1);
    expect(role.permissions).toEqual(['jrc_contact_center_view']);
  });

  it('preserves category changes through a revision conflict and requires fresh review', async () => {
    store.dispatch.mockRejectedValueOnce(new Error('stale_role_revision'));
    CustomRoleAPI.show.mockResolvedValueOnce({
      data: {
        ...role,
        permissions: ['jrc_contact_center_view', 'jrc_contact_center_monitor'],
        revision: 'current-role-revision',
      },
    });
    const wrapper = mountEditor();
    await flushPromises();
    await wrapper.get('[data-role-category="special"]').trigger('click');
    await wrapper.get('#jrc_contact_center_recordings_listen').setValue(true);
    await wrapper.get('[data-role-category="additional"]').trigger('click');
    await wrapper.get('#jrc_contact_center_configure').setValue(true);
    await wrapper.get('form').trigger('submit');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(wrapper.get('button[type="submit"]').element.disabled).toBe(true);
    await wrapper.get('[data-role-category="special"]').trigger('click');
    expect(
      wrapper.get('#jrc_contact_center_recordings_listen').element.checked
    ).toBe(true);
    await wrapper.get('[data-role-conflict] button').trigger('click');
    await flushPromises();
    expect(CustomRoleAPI.show).toHaveBeenCalledWith(role.id);
    expect(wrapper.find('[data-role-review]').exists()).toBe(false);
    expect(wrapper.get('#jrc_contact_center_monitor').element.checked).toBe(
      false
    );
    expect(wrapper.get('#jrc_contact_center_configure').element.checked).toBe(
      true
    );
    await wrapper.get('form').trigger('submit');
    expect(wrapper.get('[data-role-review]').text()).toContain('monitorar');
    expect(wrapper.get('[data-role-review]').text()).toContain(
      'ouvir gravações'
    );
    expect(store.dispatch).toHaveBeenCalledTimes(1);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(store.dispatch).toHaveBeenLastCalledWith(
      'customRole/updateCustomRole',
      expect.objectContaining({
        expected_revision: 'current-role-revision',
        permissions: [
          'jrc_contact_center_view',
          'jrc_contact_center_recordings_listen',
          'jrc_contact_center_configure',
        ],
      })
    );
  });

  it('keeps review on navigation but requires reviewing again after editing another category', async () => {
    const wrapper = mountEditor();
    await flushPromises();
    await wrapper.get('form').trigger('submit');
    expect(wrapper.find('[data-role-review]').exists()).toBe(true);
    await wrapper.get('[data-role-category="special"]').trigger('click');
    expect(wrapper.find('[data-role-review]').exists()).toBe(true);
    await wrapper.get('#jrc_contact_center_recordings_listen').setValue(true);
    expect(wrapper.find('[data-role-review]').exists()).toBe(false);
    await wrapper.get('form').trigger('submit');
    expect(wrapper.find('[data-role-review]').exists()).toBe(true);
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('preserves unavailable selections visibly as read-only without offering new feature grants', async () => {
    const selectedRole = {
      ...role,
      permissions: [...role.permissions, 'jrc_service_desk_tasks_view'],
    };
    const wrapper = mountEditor(selectedRole);
    await flushPromises();
    const preserved = wrapper.get('[data-preserved-role-permissions]');
    expect(preserved.text()).toContain('View Service Desk tasks');
    expect(preserved.find('input').exists()).toBe(false);
    expect(wrapper.find('#jrc_service_desk_tasks_view').exists()).toBe(false);
    expect(wrapper.find('#jrc_projects_project_create').exists()).toBe(false);
    await wrapper.get('[data-role-category="special"]').trigger('click');
    await wrapper.get('#jrc_contact_center_recordings_listen').setValue(true);
    await wrapper.get('form').trigger('submit');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(store.dispatch).toHaveBeenCalledWith(
      'customRole/updateCustomRole',
      expect.objectContaining({
        permissions: [
          'jrc_contact_center_view',
          'jrc_service_desk_tasks_view',
          'jrc_contact_center_recordings_listen',
        ],
      })
    );
  });

  it('shows each enabled native module catalog exactly once without selecting anything automatically', async () => {
    features.value = [
      'jrc_contact_center',
      'jrc_relationship',
      'jrc_service_desk',
      'jrc_projects',
      'jrc_approvals',
    ];
    const wrapper = mountEditor(null);
    await flushPromises();
    const expected = [
      ...AVAILABLE_CUSTOM_ROLE_PERMISSIONS,
      ...RELATIONSHIP_CUSTOM_ROLE_PERMISSIONS,
      ...CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS,
      ...SERVICE_DESK_CUSTOM_ROLE_PERMISSIONS,
      ...PROJECT_CUSTOM_ROLE_PERMISSIONS,
      ...APPROVAL_CUSTOM_ROLE_PERMISSIONS,
    ].sort();
    expect(
      wrapper
        .findAll('input[name="permissions"]')
        .map(input => input.attributes('value'))
        .sort()
    ).toEqual(expected);
    expect(wrapper.findAll('input[type="checkbox"]:checked')).toHaveLength(0);
    expect(wrapper.get('button[type="submit"]').element.disabled).toBe(true);
    expect(wrapper.get('[data-role-module="service_desk"]').text()).toContain(
      'Service Desk'
    );
    expect(wrapper.get('[data-role-module="projects"]').text()).toContain(
      'Projetos'
    );
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('retains selection when a feature leaves the available catalog during editing', async () => {
    features.value = ['jrc_contact_center', 'jrc_service_desk'];
    const wrapper = mountEditor();
    await flushPromises();
    await wrapper.get('#jrc_service_desk_tasks_view').setValue(true);
    features.value = ['jrc_contact_center'];
    await flushPromises();
    expect(wrapper.find('#jrc_service_desk_tasks_view').exists()).toBe(false);
    expect(wrapper.get('[data-preserved-role-permissions]').text()).toContain(
      'View Service Desk tasks'
    );
    expect(wrapper.get('#jrc_contact_center_view').element.checked).toBe(true);
    features.value = ['jrc_contact_center', 'jrc_service_desk'];
    await flushPromises();
    expect(wrapper.get('#jrc_service_desk_tasks_view').element.checked).toBe(
      true
    );
    expect(wrapper.find('[data-preserved-role-permissions]').exists()).toBe(
      false
    );
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('keeps future catalog permissions editable and unknown selected permissions visible without inventing labels', async () => {
    const wrapper = mount(NativeRolePermissions, {
      props: {
        permissions: ['jrc_contact_center_view', 'future_native_permission'],
        modelValue: ['former_native_permission'],
        permissionLabel: permission =>
          `CUSTOM_ROLE.PERMISSIONS.${permission.toUpperCase()}`,
      },
      global,
    });
    await wrapper
      .get('input[type="search"]')
      .setValue('future_native_permission');
    expect(
      wrapper.get('[data-role-module="other"] th[scope="rowgroup"]').text()
    ).toBe('Permissions');
    const matrixScroll = wrapper.get('[data-native-role-matrix-scroll]');
    expect(matrixScroll.classes()).toEqual(
      expect.arrayContaining(['max-h-96', 'overflow-auto'])
    );
    expect(matrixScroll.attributes('tabindex')).toBe('0');
    expect(matrixScroll.attributes('role')).toBe('region');
    expect(wrapper.get('label[for="future_native_permission"]').text()).toBe(
      'future_native_permission'
    );
    expect(wrapper.get('[data-preserved-role-permissions]').text()).toContain(
      'former_native_permission'
    );
    expect(wrapper.find('#former_native_permission').exists()).toBe(false);
    await wrapper.get('#future_native_permission').setValue(true);
    expect(wrapper.emitted('update:modelValue')).toEqual([
      [['former_native_permission', 'future_native_permission']],
    ]);
  });

  it('provides keyboard tab navigation with matching panels without submitting or changing grants', async () => {
    const wrapper = mountEditor();
    await flushPromises();
    const tabs = wrapper.findAll('[role="tab"]');
    tabs.forEach(tab => {
      expect(tab.attributes('type')).toBe('button');
      const panel = wrapper.get(`[id="${tab.attributes('aria-controls')}"]`);
      expect(panel.attributes('aria-labelledby')).toBe(tab.attributes('id'));
    });
    await tabs[0].trigger('keydown', { key: 'ArrowRight' });
    expect(tabs[1].attributes('aria-selected')).toBe('true');
    expect(tabs[1].attributes('tabindex')).toBe('0');
    expect(document.activeElement).toBe(tabs[1].element);
    await tabs[1].trigger('keydown', { key: 'End' });
    expect(tabs[3].attributes('aria-selected')).toBe('true');
    await tabs[3].trigger('keydown', { key: 'ArrowRight' });
    expect(tabs[0].attributes('aria-selected')).toBe('true');
    await tabs[0].trigger('keydown', { key: 'ArrowLeft' });
    expect(tabs[3].attributes('aria-selected')).toBe('true');
    await tabs[3].trigger('keydown', { key: 'Home' });
    expect(tabs[0].attributes('aria-selected')).toBe('true');
    expect(wrapper.findAll('input[type="checkbox"]:checked')).toHaveLength(1);
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('uses the native per-permission Portuguese fallback and preserves the draft when locale changes', async () => {
    const i18n = createI18n({
      legacy: false,
      locale: 'pt_BR',
      fallbackLocale: 'en',
      messages: {
        en: {
          ...roleLocale,
          ...settingsLocale,
          ...contactCenterLocale,
          ...teamsLocale,
        },
        pt_BR: {
          ...portugueseRoleLocale,
          ...portugueseSettingsLocale,
          ...contactCenterLocale,
          ...teamsLocale,
        },
      },
    });
    const wrapper = mount(NativeRoleEditor, {
      props: { roles: [role], selectedRole: role },
      global: { ...global, plugins: [i18n] },
    });
    await flushPromises();
    expect(wrapper.get('[data-role-category="special"]').text()).toBe(
      'Acesso especial'
    );
    expect(
      wrapper.get('[data-role-module="contacts"] th[scope="rowgroup"]').text()
    ).toBe('Contatos');
    await wrapper.get('[data-role-category="special"]').trigger('click');
    expect(
      wrapper.get('label[for="jrc_contact_center_recordings_listen"]').text()
    ).toBe('Call Center: ouvir gravações');
    await wrapper.get('#jrc_contact_center_recordings_listen').setValue(true);
    i18n.global.locale.value = 'en';
    await flushPromises();
    expect(
      wrapper.get('[data-role-module="contacts"] th[scope="rowgroup"]').text()
    ).toBe('Contacts');
    expect(
      wrapper.get('[data-role-category="special"]').attributes('aria-selected')
    ).toBe('true');
    expect(
      wrapper.get('#jrc_contact_center_recordings_listen').element.checked
    ).toBe(true);
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('shows an empty category after the native feature is removed without enabling unavailable controls', async () => {
    const wrapper = mountEditor();
    await flushPromises();
    await wrapper.get('[data-role-category="pabx"]').trigger('click');
    features.value = [];
    await flushPromises();
    const panel = wrapper.get('[data-role-category-panel="pabx"]');
    expect(panel.isVisible()).toBe(true);
    expect(panel.text()).toBe('Nenhuma permissão disponível nesta categoria.');
    expect(panel.find('input').exists()).toBe(false);
    expect(wrapper.get('[data-preserved-role-permissions]').text()).toContain(
      'visualizar módulo'
    );
    expect(store.dispatch).not.toHaveBeenCalled();
  });

  it('preserves the default native editor without category markup or revision opt-in', async () => {
    const wrapper = mount(CustomRoleModal, {
      props: { mode: 'edit', selectedRole: role },
      global,
    });
    await flushPromises();
    expect(wrapper.find('[data-native-role-permissions]').exists()).toBe(false);
    expect(wrapper.find('[role="tablist"]').exists()).toBe(false);
    expect(wrapper.findAll('input[name="permissions"]')).toHaveLength(
      AVAILABLE_CUSTOM_ROLE_PERMISSIONS.length +
        CONTACT_CENTER_CUSTOM_ROLE_PERMISSIONS.length
    );
    expect(wrapper.get('#jrc_contact_center_publish').isVisible()).toBe(true);
    await wrapper.get('#jrc_contact_center_recordings_listen').setValue(true);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(store.dispatch).toHaveBeenCalledExactlyOnceWith(
      'customRole/updateCustomRole',
      {
        id: role.id,
        name: role.name,
        description: role.description,
        permissions: [
          'jrc_contact_center_view',
          'jrc_contact_center_recordings_listen',
        ],
      }
    );
  });
});

it('searches the authorized native catalogue by normalized label, module and exact permission code without changing the draft', async () => {
  const wrapper = mount(NativeRolePermissions, {
    props: {
      permissions: [
        'jrc_contact_center_view',
        'jrc_contact_center_operate',
        'future_native_permission',
      ],
      modelValue: ['jrc_contact_center_view'],
      permissionLabel: permission =>
        permission === 'jrc_contact_center_view'
          ? 'Visualização do atendimento'
          : permission,
    },
    global,
  });
  const search = wrapper.get('input[type="search"]');
  await search.setValue('VISUALIZACAO');
  expect(
    wrapper
      .findAll('input[type="checkbox"]')
      .map(input => input.attributes('value'))
  ).toEqual(['jrc_contact_center_view']);
  await search.setValue('visualizar');
  expect(wrapper.findAll('input[type="checkbox"]')).toHaveLength(1);
  await search.setValue('call center');
  expect(wrapper.findAll('input[type="checkbox"]')).toHaveLength(2);
  await search.setValue('FUTURE_NATIVE_PERMISSION');
  expect(
    wrapper
      .findAll('input[type="checkbox"]')
      .map(input => input.attributes('value'))
  ).toEqual(['future_native_permission']);
  expect(wrapper.emitted('update:modelValue')).toBeUndefined();
});

it('keeps selected rights outside the search in the real native reviewed save payload', async () => {
  features.value = ['jrc_contact_center', 'jrc_service_desk'];
  const wrapper = mountEditor();
  await flushPromises();
  await wrapper
    .get('input[type="search"]')
    .setValue('jrc_service_desk_tickets_view');
  expect(wrapper.find('#jrc_contact_center_view').exists()).toBe(false);
  await wrapper.get('#jrc_service_desk_tickets_view').setValue(true);
  expect(store.dispatch).not.toHaveBeenCalled();
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(store.dispatch).not.toHaveBeenCalled();
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(store.dispatch).toHaveBeenCalledWith(
    'customRole/updateCustomRole',
    expect.objectContaining({
      permissions: expect.arrayContaining([
        'jrc_contact_center_view',
        'jrc_service_desk_tickets_view',
      ]),
    })
  );
  expect(role.permissions).toEqual(['jrc_contact_center_view']);
});

it('announces empty search results, keeps the complete draft and prevents Enter from submitting the role', async () => {
  const wrapper = mountEditor();
  await flushPromises();
  await wrapper
    .get('textarea')
    .setValue('SYNTHETIC draft retained across search');
  const search = wrapper.get('input[type="search"]');
  await search.setValue('SYNTHETIC no such native permission');
  expect(
    wrapper
      .get('[data-role-category-panel="modules"] [data-role-search-empty]')
      .attributes('role')
  ).toBe('status');
  const event = new KeyboardEvent('keydown', {
    key: 'Enter',
    bubbles: true,
    cancelable: true,
  });
  search.element.dispatchEvent(event);
  await flushPromises();
  expect(event.defaultPrevented).toBe(true);
  expect(store.dispatch).not.toHaveBeenCalled();
  await search.setValue('');
  expect(wrapper.get('#jrc_contact_center_view').element.checked).toBe(true);
  expect(wrapper.get('textarea').element.value).toBe(
    'SYNTHETIC draft retained across search'
  );
});
