import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { computed, ref } from 'vue';
import { enableAutoUnmount, mount } from '@vue/test-utils';
import EndingAutomationEditor from './EndingAutomationEditor.vue';

const state = vi.hoisted(() => ({ editor: null }));
vi.mock('../composables/useEndingAutomationEditor', () => ({
  useEndingAutomationEditor: () => state.editor,
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
enableAutoUnmount(afterEach);

const create = () =>
  mount(EndingAutomationEditor, {
    props: { accountId: '1' },
    global: {
      stubs: {
        AcwRuleTarget: true,
        ConfigurationRevisionConflict: true,
        EndingProjectTaskConfiguration: true,
        EndingCrmConfiguration: true,
        EndingServiceDeskConfiguration: true,
        EndingRuleActivation: true,
      },
    },
  });

beforeEach(() => {
  const draft = ref({
    code: 'SYNTHETIC_MANUAL',
    name: 'SYNTHETIC manual rule',
    reason_code: 'SYNTHETIC_REASON',
    queue_id: 12,
    timing: 'call_end',
    execution_mode: 'agent_confirmation',
    active: true,
    conditions: { outcome_codes: [] },
    actions: [
      { kind: 'project_task', parameters: { title: 'SYNTHETIC task' } },
    ],
  });
  const initial = JSON.stringify(draft.value);
  state.editor = {
    items: ref([]),
    meta: ref({ page: 1, pages: 1, total: 1 }),
    q: ref(''),
    status: ref('all'),
    page: ref(1),
    draft,
    source: ref(null),
    persisted: ref(true),
    reasons: ref([{ code: 'SYNTHETIC_REASON', name: 'SYNTHETIC reason' }]),
    crmOptions: ref({ configuration_available: false, activity_types: [] }),
    serviceDeskOptions: ref({ configuration_available: false }),
    nicoOptions: ref({
      reference_available: false,
      configuration_available: false,
    }),
    destinationPresentations: ref({}),
    loading: ref(false),
    saving: ref(false),
    sourceLoading: ref(false),
    error: ref(''),
    reviewed: ref(true),
    saved: ref(false),
    dirty: computed(() => JSON.stringify(draft.value) !== initial),
    canSave: ref(false),
    activationRevision: ref('synthetic-revision'),
    revision: {
      state: { conflict: false },
      reviewed: () => false,
      reload: vi.fn(),
    },
    save: vi.fn(),
    deny: vi.fn(),
    discard: vi.fn(),
    selectQueue: vi.fn(),
    reviewConflict: vi.fn(),
  };
});

// Component interaction checks, not substitutes for native authority or Chrome.
describe('explicit manual automation version choice', () => {
  it('preserves a historical manual rule on opening without preparing or saving it', () => {
    const wrapper = create();
    expect(state.editor.draft.value.destination_schema_version).toBeUndefined();
    expect(wrapper.find('[data-enable-ending-manual-flow]').exists()).toBe(
      true
    );
    expect(
      wrapper.findComponent({ name: 'EndingRuleActivation' }).exists()
    ).toBe(false);
    expect(state.editor.save).not.toHaveBeenCalled();
    expect(state.editor.reviewed.value).toBe(true);
  });

  it('requires an explicit version choice and invalidates the old review while retaining all destinations', async () => {
    const wrapper = create();
    const actions = JSON.stringify(state.editor.draft.value.actions);
    await wrapper.get('[data-enable-ending-manual-flow]').trigger('click');
    expect(state.editor.draft.value.destination_schema_version).toBe(2);
    expect(JSON.stringify(state.editor.draft.value.actions)).toBe(actions);
    expect(state.editor.reviewed.value).toBe(false);
    expect(state.editor.dirty.value).toBe(true);
    expect(state.editor.save).not.toHaveBeenCalled();
    expect(
      wrapper.find('[data-ending-manual-activation-pending]').exists()
    ).toBe(false);
    expect(
      wrapper.findComponent({ name: 'EndingRuleActivation' }).exists()
    ).toBe(false);
  });

  it('chooses the typed flow only when the user selects individual confirmation', async () => {
    state.editor.draft.value.execution_mode = 'automatic';
    const wrapper = create();
    expect(state.editor.draft.value.destination_schema_version).toBeUndefined();
    await wrapper
      .get('[data-ending-execution-mode]')
      .setValue('agent_confirmation');
    expect(state.editor.draft.value.destination_schema_version).toBe(2);
    expect(state.editor.reviewed.value).toBe(false);
    expect(state.editor.save).not.toHaveBeenCalled();
  });

  it('retains the typed destination schema when switching back to automatic and requires a new review', async () => {
    state.editor.draft.value.destination_schema_version = 2;
    const wrapper = create();
    await wrapper.get('[data-ending-execution-mode]').setValue('automatic');
    expect(state.editor.draft.value.destination_schema_version).toBe(2);
    expect(state.editor.reviewed.value).toBe(false);
    expect(state.editor.save).not.toHaveBeenCalled();
  });

  it('disables the legacy version choice while a save is in flight', async () => {
    state.editor.saving.value = true;
    const wrapper = create();
    const button = wrapper.get('[data-enable-ending-manual-flow]');
    expect(button.element.disabled).toBe(true);
    await button.trigger('click');
    expect(state.editor.draft.value.destination_schema_version).toBeUndefined();
    expect(state.editor.reviewed.value).toBe(true);
    expect(state.editor.save).not.toHaveBeenCalled();
  });
});

describe('native Service Desk rule configuration', () => {
  it('keeps the destination unavailable without the current authorized source and native context', () => {
    const wrapper = create();
    expect(
      wrapper.get('[data-ending-configure-destination="service_desk"]').element
        .disabled
    ).toBe(true);
    expect(
      wrapper.findComponent({ name: 'EndingServiceDeskConfiguration' }).exists()
    ).toBe(false);
    expect(state.editor.save).not.toHaveBeenCalled();
  });

  it('applies separately reviewed parameters while preserving the existing Project action and deferring persistence', async () => {
    state.editor.source.value = {
      id: '12',
      name: 'SYNTHETIC source queue',
      unit: { id: '13', name: 'SYNTHETIC source unit' },
      scope_revision: 'a'.repeat(64),
      configuration_available: true,
    };
    state.editor.serviceDeskOptions.value = {
      configuration_available: true,
      unit: { id: '11', name: 'SYNTHETIC mapped' },
    };
    const wrapper = create();
    const previous = JSON.stringify(state.editor.draft.value.actions);
    await wrapper
      .get('[data-ending-configure-destination="service_desk"]')
      .trigger('click');
    const panel = wrapper.findComponent({
      name: 'EndingServiceDeskConfiguration',
    });
    expect(panel.exists()).toBe(true);
    const parameters = {
      unit_id: '11',
      service_id: null,
      attributes: {
        title: 'SYNTHETIC reviewed',
        description: 'SYNTHETIC reviewed',
      },
    };
    panel.vm.$emit('save', parameters);
    await wrapper.vm.$nextTick();
    expect(
      JSON.stringify(
        state.editor.draft.value.actions.filter(
          row => row.kind === 'project_task'
        )
      )
    ).toBe(previous);
    expect(
      state.editor.draft.value.actions.find(row => row.kind === 'service_desk')
        .parameters
    ).toEqual(parameters);
    expect(state.editor.draft.value.destination_schema_version).toBe(2);
    expect(state.editor.save).not.toHaveBeenCalled();
  });

  it('preserves all parameters on cancel and removes only the explicitly selected destination', async () => {
    state.editor.source.value = {
      id: '12',
      name: 'SYNTHETIC source queue',
      unit: { id: '13', name: 'SYNTHETIC source unit' },
      scope_revision: 'a'.repeat(64),
      configuration_available: true,
    };
    state.editor.serviceDeskOptions.value = {
      configuration_available: true,
      unit: { id: '11', name: 'SYNTHETIC mapped' },
    };
    state.editor.draft.value.actions.push({
      kind: 'service_desk',
      parameters: { unit_id: '11' },
    });
    const previous = JSON.stringify(state.editor.draft.value.actions);
    const wrapper = create();
    await wrapper
      .get('[data-ending-configure-destination="service_desk"]')
      .trigger('click');
    wrapper
      .findComponent({ name: 'EndingServiceDeskConfiguration' })
      .vm.$emit('cancel');
    await wrapper.vm.$nextTick();
    expect(JSON.stringify(state.editor.draft.value.actions)).toBe(previous);
    await wrapper
      .get('[data-ending-configure-destination="service_desk"]')
      .trigger('click');
    wrapper
      .findComponent({ name: 'EndingServiceDeskConfiguration' })
      .vm.$emit('remove');
    await wrapper.vm.$nextTick();
    expect(state.editor.draft.value.actions.map(row => row.kind)).toEqual([
      'project_task',
    ]);
    expect(state.editor.save).not.toHaveBeenCalled();
  });
});

describe('current native destination guidance', () => {
  it('uses destination wording for all configured native actions without mutating or executing them', () => {
    state.editor.draft.value.actions.push({ kind: 'crm', parameters: {} });
    state.editor.draft.value.actions.push({
      kind: 'service_desk',
      parameters: { unit_id: '11' },
    });
    const original = JSON.stringify(state.editor.draft.value.actions);
    const wrapper = create();
    ['crm', 'service_desk', 'project_task'].forEach(kind => {
      expect(
        wrapper.get(`[data-ending-destination-description="${kind}"]`).text()
      ).toBe('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.DESTINATION_CONFIGURED');
    });
    expect(JSON.stringify(state.editor.draft.value.actions)).toBe(original);
    expect(state.editor.save).not.toHaveBeenCalled();
  });

  it('distinguishes an available editor and independently denied native destinations', async () => {
    state.editor.draft.value.actions = [];
    const wrapper = create();
    const description = kind =>
      wrapper.get(`[data-ending-destination-description="${kind}"]`).text();
    const key = suffix =>
      `JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.DESTINATION_${suffix}`;
    expect(description('project_task')).toBe(key('AVAILABLE'));
    expect(description('crm')).toBe(key('UNAVAILABLE'));
    expect(description('service_desk')).toBe(key('UNAVAILABLE'));
    expect(description('notifications')).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.NOTIFY_OWNER_SETUP'
    );
    expect(description('nico')).toBe(key('UNAVAILABLE'));
    state.editor.crmOptions.value.configuration_available = true;
    await wrapper.vm.$nextTick();
    expect(description('crm')).toBe(key('AVAILABLE'));
    expect(state.editor.save).not.toHaveBeenCalled();
  });
});

describe('independent optional Nico destination selection', () => {
  it('distinguishes native authority from provider availability without changing the rule', async () => {
    const wrapper = create();
    const description = () =>
      wrapper.get('[data-ending-destination-description="nico"]').text();
    expect(description()).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.DESTINATION_UNAVAILABLE'
    );
    state.editor.nicoOptions.value.reference_available = true;
    await wrapper.vm.$nextTick();
    expect(description()).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.NICO_UNAVAILABLE'
    );
    state.editor.nicoOptions.value.configuration_available = true;
    await wrapper.vm.$nextTick();
    expect(description()).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.DESTINATION_AVAILABLE'
    );
    expect(state.editor.draft.value.destination_schema_version).toBeUndefined();
    expect(state.editor.save).not.toHaveBeenCalled();
  });

  it('adds only an explicitly reviewed inactive Nico destination and preserves native Project parameters', async () => {
    state.editor.draft.value.active = false;
    state.editor.nicoOptions.value.reference_available = true;
    const project = JSON.parse(
      JSON.stringify(state.editor.draft.value.actions[0])
    );
    const wrapper = create();
    await wrapper
      .get('[data-ending-configure-destination="nico"]')
      .trigger('click');
    const configuration = wrapper.get('[data-ending-nico-configuration]');
    expect(
      configuration.get('[data-ending-nico-apply]').attributes('disabled')
    ).toBeDefined();
    await configuration.get('[data-ending-nico-reviewed]').setValue(true);
    await configuration.get('[data-ending-nico-apply]').trigger('click');
    expect(state.editor.draft.value.destination_schema_version).toBe(3);
    expect(state.editor.draft.value.actions).toEqual([
      project,
      { kind: 'nico', parameters: {} },
    ]);
    expect(state.editor.draft.value.active).toBe(false);
    expect(state.editor.save).not.toHaveBeenCalled();
  });
});

// Interaction tests of authorized data, not a substitute for native Chrome.
describe('authorized ending-rule list summaries', () => {
  const list = () => {
    const row = JSON.parse(JSON.stringify(state.editor.draft.value));
    state.editor.items.value = [row];
    state.editor.draft.value = null;
    state.editor.edit = vi.fn();
    return row;
  };
  it('shows reason, configured destinations and explicit mode without opening or saving', () => {
    const row = list();
    row.actions.push(
      { kind: 'crm', parameters: {} },
      { kind: 'service_desk', parameters: {} }
    );
    const wrapper = create();
    expect(wrapper.get('[data-ending-rule-summary-reason]').text()).toBe(
      'SYNTHETIC reason'
    );
    expect(
      wrapper
        .findAll('[data-ending-rule-summary-destination]')
        .map(value => value.attributes('data-ending-rule-summary-destination'))
    ).toEqual(['project_task', 'crm', 'service_desk']);
    expect(wrapper.get('[data-ending-rule-summary-mode]').text()).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.MODES.agent_confirmation'
    );
    expect(state.editor.save).not.toHaveBeenCalled();
    expect(state.editor.edit).not.toHaveBeenCalled();
  });
  it('shows only known project priorities and the currently authorized Service Desk label', () => {
    const row = list();
    row.actions[0].parameters = { attributes: { priority: 'high' } };
    row.actions.push({
      kind: 'service_desk',
      parameters: { attributes: { priority_id: '91' } },
    });
    state.editor.destinationPresentations.value = {
      [row.code]: {
        service_desk: {
          priority: { id: '91', name: 'SYNTHETIC native priority' },
        },
      },
    };
    const original = JSON.stringify(row);
    const wrapper = create();
    expect(
      wrapper.get('[data-ending-rule-summary-priority="project_task"]').text()
    ).toContain('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.PRIORITIES.high');
    expect(
      wrapper.get('[data-ending-rule-summary-priority="service_desk"]').text()
    ).toContain('SYNTHETIC native priority');
    expect(JSON.stringify(row)).toBe(original);
    expect(state.editor.save).not.toHaveBeenCalled();
    expect(state.editor.edit).not.toHaveBeenCalled();
  });

  it('does not infer a Service Desk priority from an ID or unrelated private parameters', () => {
    const row = list();
    row.actions = [
      {
        kind: 'service_desk',
        parameters: {
          attributes: { priority_id: '91', title: 'SYNTHETIC private title' },
        },
      },
    ];
    const wrapper = create();
    const summary = wrapper.get('[data-ending-rule-summary-priorities]');
    expect(summary.text()).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.LIST_NO_PRIORITY'
    );
    expect(summary.text()).not.toContain('91');
    expect(wrapper.text()).not.toContain('SYNTHETIC private title');
    expect(state.editor.save).not.toHaveBeenCalled();
  });

  it('does not render arbitrary project priority values as native labels', () => {
    const row = list();
    row.actions[0].parameters = {
      attributes: { priority: 'SYNTHETIC private value' },
    };
    const wrapper = create();
    expect(wrapper.get('[data-ending-rule-summary-priorities]').text()).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.LIST_NO_PRIORITY'
    );
    expect(wrapper.text()).not.toContain('SYNTHETIC private value');
  });

  it('does not invent a shared priority for CRM, notifications or Nico', () => {
    const row = list();
    row.actions = ['crm', 'nico'].map(kind => ({ kind, parameters: {} }));
    row.notify_owner = true;
    const wrapper = create();
    expect(wrapper.findAll('[data-ending-rule-summary-priority]')).toHaveLength(
      0
    );
    expect(wrapper.get('[data-ending-rule-summary-priorities]').text()).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.LIST_NO_PRIORITY'
    );
    expect(state.editor.save).not.toHaveBeenCalled();
  });

  it('withdraws the Service Desk priority immediately when its native presentation is revoked', async () => {
    const row = list();
    row.actions = [{ kind: 'service_desk', parameters: {} }];
    state.editor.destinationPresentations.value = {
      [row.code]: {
        service_desk: {
          priority: { id: '91', name: 'SYNTHETIC withdrawn priority' },
        },
      },
    };
    const wrapper = create();
    expect(wrapper.text()).toContain('SYNTHETIC withdrawn priority');
    state.editor.destinationPresentations.value = {};
    await wrapper.vm.$nextTick();
    expect(
      wrapper
        .find('[data-ending-rule-summary-priority="service_desk"]')
        .exists()
    ).toBe(false);
    expect(wrapper.text()).not.toContain('SYNTHETIC withdrawn priority');
    state.editor.items.value = [];
    await wrapper.vm.$nextTick();
    expect(wrapper.find('[data-ending-rule-summary-priorities]').exists()).toBe(
      false
    );
    expect(state.editor.save).not.toHaveBeenCalled();
  });

  it('keeps exact outcome restrictions and the historical reason code without inventing a label', () => {
    const row = list();
    row.conditions.outcome_codes = ['SYNTHETIC_NO_ANSWER', 'SYNTHETIC_RETURN'];
    row.reason_code = 'SYNTHETIC_HISTORICAL';
    const wrapper = create();
    expect(wrapper.get('[data-ending-rule-summary-conditions]').text()).toBe(
      'SYNTHETIC_NO_ANSWER, SYNTHETIC_RETURN'
    );
    expect(wrapper.get('[data-ending-rule-summary-reason]').text()).toBe(
      'SYNTHETIC_HISTORICAL'
    );
    expect(state.editor.save).not.toHaveBeenCalled();
  });
  it('distinguishes empty configuration and unrestricted final outcomes from execution success', () => {
    const row = list();
    row.actions = [];
    row.execution_mode = '';
    const wrapper = create();
    expect(wrapper.get('[data-ending-rule-summary-destinations]').text()).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.LIST_NO_DESTINATIONS'
    );
    expect(wrapper.get('[data-ending-rule-summary-conditions]').text()).toBe(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.LIST_NO_CONDITIONS'
    );
    expect(wrapper.find('[data-ending-rule-summary-mode]').exists()).toBe(
      false
    );
    expect(
      wrapper.findAll('[data-ending-rule-summary-destination]')
    ).toHaveLength(0);
    expect(state.editor.save).not.toHaveBeenCalled();
  });
  it('omits all private parameters and clears summaries when native authority withdraws rows', async () => {
    const row = list();
    row.actions[0].parameters = {
      private_project_name: 'SYNTHETIC PRIVATE PROJECT',
      project_id: '9007199254740990',
      token: 'SYNTHETIC PRIVATE TOKEN',
    };
    const wrapper = create();
    expect(wrapper.text()).not.toMatch(
      /SYNTHETIC PRIVATE PROJECT|9007199254740990|SYNTHETIC PRIVATE TOKEN/
    );
    state.editor.items.value = [];
    await wrapper.vm.$nextTick();
    expect(wrapper.find('[data-ending-rule-summary]').exists()).toBe(false);
    expect(state.editor.save).not.toHaveBeenCalled();
  });
  it('opens the exact native row without changing parameters or saving on selection', async () => {
    const row = list();
    const original = JSON.stringify(row);
    const wrapper = create();
    await wrapper.get('[data-ending-rule-edit]').trigger('click');
    expect(state.editor.edit).toHaveBeenCalledTimes(1);
    expect(state.editor.edit).toHaveBeenCalledWith(row);
    expect(JSON.stringify(row)).toBe(original);
    expect(state.editor.save).not.toHaveBeenCalled();
  });
});

describe('prospective native responsible-recipient notification option', () => {
  it('prepares a new notification-capable version only after explicit choice without changing automatic execution or historical fields', async () => {
    state.editor.draft.value.execution_mode = 'automatic';
    const before = JSON.stringify(state.editor.draft.value.actions);
    const wrapper = create();
    await wrapper
      .get('[data-prepare-ending-notification-version]')
      .trigger('click');
    expect(state.editor.draft.value.destination_schema_version).toBe(2);
    expect(state.editor.draft.value.execution_mode).toBe('automatic');
    expect(state.editor.draft.value).not.toHaveProperty('notify_owner');
    expect(JSON.stringify(state.editor.draft.value.actions)).toBe(before);
    expect(state.editor.reviewed.value).toBe(false);
    expect(state.editor.save).not.toHaveBeenCalled();
    expect(
      wrapper
        .get('[data-ending-configure-destination="notifications"]')
        .attributes('disabled')
    ).toBeUndefined();
  });
  it('preserves absent notification configuration and the historical destination schema on opening', () => {
    const wrapper = create();
    expect(
      wrapper.find('[data-ending-notification-configuration]').exists()
    ).toBe(false);
    expect(
      wrapper
        .get('[data-ending-configure-destination="notifications"]')
        .attributes('disabled')
    ).toBeDefined();
    expect(state.editor.draft.value).not.toHaveProperty('notify_owner');
    expect(state.editor.draft.value).not.toHaveProperty(
      'destination_schema_version'
    );
    expect(state.editor.save).not.toHaveBeenCalled();
  });
  it('requires the destination popup and explicit review before changing the versioned draft without selecting a recipient or saving', async () => {
    state.editor.draft.value.destination_schema_version = 2;
    const before = JSON.stringify(state.editor.draft.value.actions);
    const wrapper = create();
    await wrapper
      .get('[data-ending-configure-destination="notifications"]')
      .trigger('click');
    const configuration = wrapper.get(
      '[data-ending-notification-configuration]'
    );
    await configuration.get('[data-ending-notify-owner]').setValue(true);
    expect(state.editor.draft.value).not.toHaveProperty('notify_owner');
    expect(
      configuration
        .get('[data-ending-notification-apply]')
        .attributes('disabled')
    ).toBeDefined();
    await configuration
      .get('[data-ending-notification-reviewed]')
      .setValue(true);
    await configuration
      .get('[data-ending-notification-apply]')
      .trigger('click');
    expect(state.editor.draft.value.notify_owner).toBe(true);
    expect(state.editor.reviewed.value).toBe(false);
    expect(JSON.stringify(state.editor.draft.value.actions)).toBe(before);
    expect(wrapper.find('input[type="email"]').exists()).toBe(false);
    expect(state.editor.save).not.toHaveBeenCalled();
  });
  it('discards cancelled popup changes and permits only an explicitly reviewed false without removing destinations', async () => {
    state.editor.draft.value.destination_schema_version = 2;
    state.editor.draft.value.notify_owner = true;
    const wrapper = create();
    await wrapper
      .get('[data-ending-configure-destination="notifications"]')
      .trigger('click');
    await wrapper.get('[data-ending-notify-owner]').setValue(false);
    await wrapper.get('[data-ending-notification-cancel]').trigger('click');
    expect(state.editor.draft.value.notify_owner).toBe(true);
    await wrapper
      .get('[data-ending-configure-destination="notifications"]')
      .trigger('click');
    expect(wrapper.get('[data-ending-notify-owner]').element.checked).toBe(
      true
    );
    await wrapper.get('[data-ending-notify-owner]').setValue(false);
    await wrapper.get('[data-ending-notification-reviewed]').setValue(true);
    await wrapper.get('[data-ending-notification-apply]').trigger('click');
    expect(state.editor.draft.value.notify_owner).toBe(false);
    expect(state.editor.draft.value.actions).toHaveLength(1);
    expect(state.editor.reviewed.value).toBe(false);
    expect(state.editor.save).not.toHaveBeenCalled();
  });
  it('does not open or mutate notification configuration when editing is locked or no native destination exists', async () => {
    state.editor.draft.value.destination_schema_version = 2;
    state.editor.draft.value.actions = [];
    const wrapper = create();
    expect(
      wrapper
        .get('[data-ending-configure-destination="notifications"]')
        .attributes('disabled')
    ).toBeDefined();
    expect(
      wrapper.find('[data-ending-notification-configuration]').exists()
    ).toBe(false);
    expect(state.editor.draft.value).not.toHaveProperty('notify_owner');
    state.editor.draft.value.actions = [
      { kind: 'project_task', parameters: {} },
    ];
    state.editor.saving.value = true;
    await wrapper.vm.$nextTick();
    expect(
      wrapper
        .get('[data-ending-configure-destination="notifications"]')
        .attributes('disabled')
    ).toBeDefined();
    expect(state.editor.draft.value).not.toHaveProperty('notify_owner');
  });
});
