import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, h, ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import { useEndingAutomationEditor } from './useEndingAutomationEditor';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    acwPolicy: vi.fn(),
    endingRules: vi.fn(),
    endingRuleSourceContext: vi.fn(),
    saveEndingRule: vi.fn(),
  },
}));
enableAutoUnmount(afterEach);
const original = 'a'.repeat(64);
const refreshed = 'b'.repeat(64);
const stored = () => ({
  code: 'SYNTHETIC_RULE',
  name: 'SYNTHETIC private rule',
  reason_code: 'SYNTHETIC_REASON',
  queue_id: '8',
  timing: 'call_end',
  execution_mode: 'automatic',
  active: true,
  conditions: { outcome_codes: [] },
  scope: {
    integrity_sha256: original,
    queue_scope_version_id: '9',
    unit_id: '7',
    issuer_company_id: '5',
    business_unit_id: '6',
  },
  actions: [
    {
      kind: 'project_task',
      parameters: {
        project_id: '10',
        due_after_days: null,
        attributes: {
          title: 'SYNTHETIC private task',
          priority: 'medium',
          board_column_id: '11',
          estimated_minutes: 0,
        },
      },
    },
  ],
});
const listed = (
  rows = [stored()],
  account = '1',
  revision = original,
  contextRevision = revision
) => ({
  data: {
    account_id: account,
    items: rows,
    revision,
    editor_context: {
      id: account,
      revision: contextRevision,
      voice_reason_catalog: {
        version: 1,
        entries: [
          { code: 'SYNTHETIC_REASON', name: 'SYNTHETIC reason', active: true },
        ],
      },
    },
    configuration_only: true,
    execution_available: false,
    meta: {
      page: 1,
      per_page: 10,
      total: rows.length,
      pages: rows.length ? 1 : 0,
    },
  },
});
const source = (account = '1', id = '8', revision = original) => ({
  data: {
    account_id: account,
    item: {
      id,
      name: 'SYNTHETIC queue',
      unit: { id: '7', name: 'SYNTHETIC unit' },
      scope_revision: revision,
      configuration_available: true,
      execution_available: false,
    },
  },
});
const mountEditor = () => {
  const accountId = ref('1');
  let editor;
  const wrapper = mount(
    defineComponent({
      setup() {
        editor = useEndingAutomationEditor({ accountId });
        return () => h('div');
      },
    })
  );
  return { wrapper, accountId, editor };
};
const deferred = () => {
  let resolve;
  const promise = new Promise(done => {
    resolve = done;
  });
  return { promise, resolve };
};
beforeEach(() => {
  vi.clearAllMocks();
  API.acwPolicy.mockRejectedValue({ response: { status: 401 } });
  API.endingRules.mockResolvedValue(listed());
  API.endingRuleSourceContext.mockResolvedValue(source());
  API.saveEndingRule.mockResolvedValue({
    data: { account_id: '1', revision: refreshed, item: stored() },
  });
});

describe('authorized operational ending-rule editor', () => {
  it('allows an explicitly reviewed typed Service Desk action through the real editor state without replacing its Project sibling', async () => {
    const native = source();
    native.data.item.service_desk = {
      configuration_available: true,
      unit: { id: '11', name: 'SYNTHETIC authorized native unit' },
    };
    API.endingRuleSourceContext.mockResolvedValue(native);
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    const previous = JSON.parse(JSON.stringify(editor.draft.value.actions));
    const action = {
      kind: 'service_desk',
      parameters: {
        unit_id: '11',
        service_id: null,
        attributes: { title: 'SYNTHETIC reviewed ticket' },
      },
    };
    editor.draft.value.destination_schema_version = 2;
    editor.draft.value.actions.push(action);
    await flushPromises();
    expect(editor.canSave.value).toBe(false);
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(true);
    API.saveEndingRule.mockResolvedValueOnce({
      data: {
        account_id: '1',
        revision: refreshed,
        item: {
          ...stored(),
          destination_schema_version: 2,
          actions: [...previous, action],
        },
      },
    });
    await editor.save();
    expect(API.saveEndingRule).toHaveBeenCalledTimes(1);
    expect(API.saveEndingRule.mock.calls[0][1]).toMatchObject({
      destination_schema_version: 2,
      actions: [...previous, action],
    });
    expect(API.acwPolicy).not.toHaveBeenCalled();
  });

  it('blocks the reviewed Service Desk action as soon as current native availability is withdrawn and retains the draft', async () => {
    const native = source();
    native.data.item.service_desk = {
      configuration_available: true,
      unit: { id: '11', name: 'SYNTHETIC authorized native unit' },
    };
    API.endingRuleSourceContext.mockResolvedValue(native);
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.destination_schema_version = 2;
    editor.draft.value.actions.push({
      kind: 'service_desk',
      parameters: { unit_id: '11' },
    });
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(true);
    editor.source.value.service_desk.configuration_available = false;
    expect(editor.canSave.value).toBe(false);
    await editor.save();
    expect(API.saveEndingRule).not.toHaveBeenCalled();
    expect(
      editor.draft.value.actions.find(action => action.kind === 'service_desk')
        .parameters
    ).toEqual({ unit_id: '11' });
  });

  it('permits authorized Service Desk deactivation for an inactive source while preserving the existing activation block', async () => {
    const native = source();
    native.data.item.configuration_available = false;
    native.data.item.service_desk = {
      configuration_available: true,
      unit: { id: '11', name: 'SYNTHETIC authorized native unit' },
    };
    API.endingRuleSourceContext.mockResolvedValue(native);
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.destination_schema_version = 2;
    editor.draft.value.active = false;
    editor.draft.value.actions.push({
      kind: 'service_desk',
      parameters: { unit_id: '11' },
    });
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.serviceDeskOptions.value.configuration_available).toBe(true);
    expect(editor.canSave.value).toBe(true);
    editor.draft.value.active = true;
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(false);
    await editor.save();
    expect(API.saveEndingRule).not.toHaveBeenCalled();
  });

  it('does not extend the Service Desk admission to a v1 payload or unimplemented notification and Nico actions', async () => {
    const native = source();
    native.data.item.service_desk = {
      configuration_available: true,
      unit: { id: '11', name: 'SYNTHETIC authorized native unit' },
    };
    API.endingRuleSourceContext.mockResolvedValue(native);
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.actions.push({
      kind: 'service_desk',
      parameters: { unit_id: '11' },
    });
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(false);
    editor.draft.value.destination_schema_version = 2;
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(true);
    const rejectUnknownDestination = async kind => {
      editor.draft.value.actions.push({ kind, parameters: {} });
      await flushPromises();
      editor.reviewed.value = true;
      expect(editor.canSave.value).toBe(false);
      await editor.save();
      editor.draft.value.actions.pop();
    };
    await rejectUnknownDestination('notifications');
    await rejectUnknownDestination('nico');
    expect(API.saveEndingRule).not.toHaveBeenCalled();
  });

  it('keeps explicit native CRM grammar and sibling Project parameters through a reviewed save', async () => {
    const row = stored();
    row.destination_schema_version = 2;
    row.actions.push({ kind: 'crm', parameters: {} });
    const response = listed([row]);
    response.data.editor_context.destination_options = {
      crm: { configuration_available: true, activity_types: ['call'] },
    };
    API.endingRules.mockResolvedValue(response);
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.name = 'SYNTHETIC explicitly reviewed mixed destination';
    await flushPromises();
    expect(editor.canSave.value).toBe(false);
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(true);
    const updated = { ...row, name: editor.draft.value.name };
    API.saveEndingRule.mockResolvedValueOnce({
      data: { account_id: '1', revision: refreshed, item: updated },
    });
    await editor.save();
    expect(API.saveEndingRule).toHaveBeenCalledTimes(1);
    const body = API.saveEndingRule.mock.calls[0][1];
    expect(body).toMatchObject({
      destination_schema_version: 2,
      actions: row.actions,
    });
    expect(API.acwPolicy).not.toHaveBeenCalled();
  });

  it('removes a private CRM response when its matching native authority context is absent or denied', async () => {
    const row = stored();
    row.destination_schema_version = 2;
    row.actions = [
      {
        kind: 'crm',
        parameters: {
          operation: 'create_activity',
          parameters: {
            activity_type: 'call',
            title: 'SYNTHETIC private native CRM template',
          },
        },
      },
    ];
    const response = listed([row]);
    response.data.editor_context.destination_options = {
      crm: { configuration_available: false, activity_types: [] },
    };
    API.endingRules.mockResolvedValue(response);
    const { editor } = mountEditor();
    await flushPromises();
    expect(editor.items.value).toEqual([]);
    expect(editor.draft.value).toBeNull();
    expect(editor.error.value).toBe('DENIED');
    expect(editor.crmOptions.value.configuration_available).toBe(false);
    expect(API.saveEndingRule).not.toHaveBeenCalled();
  });

  it('pins activation to the actual displayed saved rule when a background list refresh sees a newer definition', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    const newer = {
      ...stored(),
      name: 'SYNTHETIC newer unreviewed definition',
    };
    API.endingRules.mockResolvedValueOnce(listed([newer], '1', refreshed));
    await editor.load();
    expect(editor.items.value[0].name).toBe(newer.name);
    expect(editor.draft.value.name).toBe('SYNTHETIC private rule');
    expect(editor.activationRevision.value).toBe(original);
    expect(API.saveEndingRule).not.toHaveBeenCalled();
  });

  it('keeps activation on the displayed snapshot through conflict review and advances it only after a reviewed save', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.revision.handleError({
      response: { data: { error: 'stale_configuration_revision' } },
    });
    API.endingRules.mockResolvedValueOnce(listed([stored()], '1', refreshed));
    await editor.revision.reload();
    expect(editor.revision.state.expected).toBe(refreshed);
    expect(editor.activationRevision.value).toBe(original);
    editor.draft.value.name = 'SYNTHETIC explicitly chosen definition';
    await flushPromises();
    editor.reviewConflict(true);
    editor.reviewed.value = true;
    const savedRevision = 'c'.repeat(64);
    API.saveEndingRule.mockResolvedValueOnce({
      data: {
        account_id: '1',
        revision: savedRevision,
        item: { ...stored(), name: editor.draft.value.name },
      },
    });
    await editor.save();
    expect(API.saveEndingRule).toHaveBeenCalledTimes(1);
    expect(API.saveEndingRule.mock.calls[0][2]).toBe(refreshed);
    expect(editor.activationRevision.value).toBe(savedRevision);
  });

  it('permits a reviewed inactive draft without a destination while keeping an active empty rule blocked', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(null);
    Object.assign(editor.draft.value, {
      code: 'SYNTHETIC_DRAFT',
      name: 'SYNTHETIC draft',
      reason_code: 'SYNTHETIC_REASON',
      timing: 'call_end',
      execution_mode: 'agent_confirmation',
    });
    await editor.selectQueue('8');
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(true);
    editor.draft.value.active = true;
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(false);
    expect(API.saveEndingRule).not.toHaveBeenCalled();
  });
  it('treats a real rule named __new__ as persisted during conflict review instead of substituting an empty new draft', async () => {
    const row = { ...stored(), code: '__new__' };
    API.endingRules.mockResolvedValue(listed([row]));
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.revision.handleError({
      response: { data: { error: 'stale_configuration_revision' } },
    });
    await editor.revision.reload();
    expect(API.endingRules).toHaveBeenLastCalledWith('1', {
      rule_code: '__new__',
      page: 1,
      per_page: 1,
    });
    expect(editor.revision.state.latest.name).toBe('SYNTHETIC private rule');
    expect(editor.revision.state.latest.code).toBe('__new__');
    expect(editor.draft.value.name).toBe('SYNTHETIC private rule');
  });
  it('loads the native private list with bounded pagination and does not execute its destination', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    expect(editor.items.value[0].code).toBe('SYNTHETIC_RULE');
    expect(API.endingRules).toHaveBeenCalledWith('1', {
      q: '',
      status: 'all',
      page: 1,
      per_page: 10,
    });
    expect(API.saveEndingRule).not.toHaveBeenCalled();
    expect(editor.draft.value).toBeNull();
  });

  it('requires an explicit execution mode for a new rule instead of assuming automation is automatic', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(null);
    expect(editor.draft.value.execution_mode).toBe('');
    expect(editor.draft.value.timing).toBe('');
    expect(editor.draft.value.active).toBe(false);
    expect(editor.canSave.value).toBe(false);
  });

  it('keeps legacy versions unselected until the operator explicitly reviews the new mode', async () => {
    const legacy = stored();
    delete legacy.execution_mode;
    API.endingRules.mockResolvedValue(listed([legacy]));
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.name = 'SYNTHETIC reviewed';
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.draft.value.execution_mode).toBe('');
    expect(editor.canSave.value).toBe(false);
    expect(legacy).not.toHaveProperty('execution_mode');
  });

  it('saves only the reviewed native version, exact source hash and explicit mode without granting authority through identifiers', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.name = 'SYNTHETIC reviewed';
    editor.draft.value.execution_mode = 'agent_confirmation';
    await flushPromises();
    expect(editor.canSave.value).toBe(false);
    editor.reviewed.value = true;
    await editor.save();
    expect(API.saveEndingRule).toHaveBeenCalledOnce();
    const [account, document, revision] = API.saveEndingRule.mock.calls[0];
    expect({ account, revision }).toEqual({ account: '1', revision: original });
    expect(document).toMatchObject({
      scope_revision: original,
      execution_mode: 'agent_confirmation',
    });
    expect(document).not.toHaveProperty('scope');
    expect(document).not.toHaveProperty('user_id');
    expect(editor.saved.value).toBe(true);
  });

  it('prevents duplicate saves while the first request is unresolved', async () => {
    const pending = deferred();
    API.saveEndingRule.mockReturnValueOnce(pending.promise);
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.name = 'SYNTHETIC changed';
    await flushPromises();
    editor.reviewed.value = true;
    const first = editor.save();
    await editor.save();
    expect(API.saveEndingRule).toHaveBeenCalledOnce();
    pending.resolve({
      data: { account_id: '1', revision: refreshed, item: stored() },
    });
    await first;
    expect(editor.saving.value).toBe(false);
  });

  it('invalidates the explicit review when any draft value changes', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.name = 'SYNTHETIC changed';
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(true);
    editor.draft.value.active = false;
    await flushPromises();
    expect(editor.reviewed.value).toBe(false);
    expect(editor.canSave.value).toBe(false);
  });

  it('keeps a stale local draft and requires comparison plus manual review of the refreshed source', async () => {
    API.saveEndingRule.mockRejectedValueOnce({
      response: {
        status: 409,
        data: { error: 'stale_configuration_revision' },
      },
    });
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.name = 'SYNTHETIC local value';
    await flushPromises();
    editor.reviewed.value = true;
    await editor.save();
    expect(editor.revision.state.conflict).toBe(true);
    expect(editor.draft.value.name).toBe('SYNTHETIC local value');
    API.endingRules.mockResolvedValueOnce(listed([stored()], '1', refreshed));
    API.endingRuleSourceContext.mockResolvedValueOnce(
      source('1', '8', refreshed)
    );
    await editor.revision.reload();
    expect(API.endingRules).toHaveBeenLastCalledWith('1', {
      rule_code: 'SYNTHETIC_RULE',
      page: 1,
      per_page: 1,
    });
    expect(editor.draft.value.scope_revision).toBe(original);
    expect(editor.canSave.value).toBe(false);
    editor.reviewConflict(true);
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.draft.value.scope_revision).toBe(refreshed);
    expect(editor.canSave.value).toBe(true);
  });

  it('preserves an uncertain network result but blocks a blind second request', async () => {
    API.saveEndingRule.mockRejectedValueOnce(
      new Error('SYNTHETIC network unavailable')
    );
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.name = 'SYNTHETIC preserved';
    await flushPromises();
    editor.reviewed.value = true;
    await editor.save();
    expect(editor.error.value).toBe('SAVE_FAILED');
    expect(editor.draft.value.name).toBe('SYNTHETIC preserved');
    await editor.save();
    expect(API.saveEndingRule).toHaveBeenCalledOnce();
  });

  it.each([401, 403, 404])(
    'removes private templates after a real HTTP%i denial during saving',
    async status => {
      API.saveEndingRule.mockRejectedValueOnce({ response: { status } });
      const { editor } = mountEditor();
      await flushPromises();
      await editor.edit(editor.items.value[0]);
      editor.draft.value.active = false;
      await flushPromises();
      editor.reviewed.value = true;
      await editor.save();
      expect(editor.error.value).toBe('DENIED');
      expect(editor.draft.value).toBeNull();
      expect(editor.items.value).toEqual([]);
      expect(editor.source.value).toBeNull();
    }
  );

  it('ignores a late private list from the previous account after a quick account switch', async () => {
    const pending = deferred();
    API.endingRules.mockReturnValueOnce(pending.promise);
    const { editor, accountId } = mountEditor();
    await flushPromises();
    API.endingRules.mockResolvedValueOnce(listed([], '2'));
    accountId.value = '2';
    await flushPromises();
    pending.resolve(listed());
    await flushPromises();
    expect(editor.items.value).toEqual([]);
    expect(editor.draft.value).toBeNull();
    expect(editor.error.value).toBe('');
  });

  it('ignores a late queue scope and clears a pending source spinner when the selection is removed', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(null);
    const pending = deferred();
    API.endingRuleSourceContext.mockReturnValueOnce(pending.promise);
    const first = editor.selectQueue('8');
    await editor.selectQueue('');
    pending.resolve(source());
    await first;
    expect(editor.source.value).toBeNull();
    expect(editor.draft.value.scope_revision).toBe('');
    expect(editor.sourceLoading.value).toBe(false);
  });

  it('does not combine a rule list with a policy from a different revision', async () => {
    API.endingRules.mockResolvedValueOnce(
      listed([stored()], '1', refreshed, original)
    );
    const { editor } = mountEditor();
    await flushPromises();
    expect(editor.error.value).toBe('LOAD_FAILED');
    expect(editor.items.value).toEqual([]);
    await editor.edit(null);
    expect(editor.draft.value).toBeNull();
  });

  it('keeps an authorized closed source available for deactivation while forbidding activation', async () => {
    const response = source();
    response.data.item.configuration_available = false;
    API.endingRuleSourceContext.mockResolvedValue(response);
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.name = 'SYNTHETIC updated';
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(false);
    editor.draft.value.active = false;
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(true);
  });

  it('rejects a list without its authorized editor context instead of requesting the global policy', async () => {
    const response = listed();
    delete response.data.editor_context;
    API.endingRules.mockResolvedValueOnce(response);
    const { editor } = mountEditor();
    await flushPromises();
    expect(editor.error.value).toBe('LOAD_FAILED');
    expect(editor.items.value).toEqual([]);
    await editor.edit(null);
    expect(editor.draft.value).toBeNull();
    expect(API.acwPolicy).not.toHaveBeenCalled();
    expect(API.saveEndingRule).not.toHaveBeenCalled();
  });

  it('rejects an embedded editor identity from another account before exposing private list data', async () => {
    const response = listed();
    response.data.editor_context.id = '2';
    API.endingRules.mockResolvedValueOnce(response);
    const { editor } = mountEditor();
    await flushPromises();
    expect(editor.error.value).toBe('LOAD_FAILED');
    expect(editor.items.value).toEqual([]);
    expect(editor.draft.value).toBeNull();
    expect(API.acwPolicy).not.toHaveBeenCalled();
    expect(API.saveEndingRule).not.toHaveBeenCalled();
  });
});

describe('optional prospective notification configuration through the native editor state', () => {
  it('does not add a notification flag while editing and saving a legacy rule', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.name = 'SYNTHETIC renamed legacy rule';
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(true);
    await editor.save();
    expect(API.saveEndingRule).toHaveBeenCalledTimes(1);
    expect(API.saveEndingRule.mock.calls[0][1]).not.toHaveProperty(
      'notify_owner'
    );
  });

  it.each([true, false])(
    'round-trips the explicitly reviewed schema-2 option %s without adding a destination',
    async value => {
      const row = {
        ...stored(),
        destination_schema_version: 2,
        notify_owner: value,
      };
      API.endingRules.mockResolvedValueOnce(listed([row]));
      const { editor } = mountEditor();
      await flushPromises();
      await editor.edit(editor.items.value[0]);
      expect(editor.draft.value.notify_owner).toBe(value);
      editor.draft.value.name = 'SYNTHETIC reviewed notification option';
      await flushPromises();
      editor.reviewed.value = true;
      expect(editor.canSave.value).toBe(true);
      API.saveEndingRule.mockResolvedValueOnce({
        data: {
          account_id: '1',
          revision: refreshed,
          item: { ...row, name: editor.draft.value.name },
        },
      });
      await editor.save();
      expect(API.saveEndingRule.mock.calls[0][1].notify_owner).toBe(value);
      expect(API.saveEndingRule.mock.calls[0][1].actions).toEqual(row.actions);
      expect(editor.draft.value.notify_owner).toBe(value);
      expect(row.notify_owner).toBe(value);
    }
  );

  it.each(['false', 0, null, [], {}])(
    'does not submit a malformed flag %j',
    async value => {
      const { editor } = mountEditor();
      await flushPromises();
      await editor.edit(editor.items.value[0]);
      editor.draft.value.destination_schema_version = 2;
      editor.draft.value.notify_owner = value;
      await flushPromises();
      editor.reviewed.value = true;
      expect(editor.canSave.value).toBe(false);
      await editor.save();
      expect(API.saveEndingRule).not.toHaveBeenCalled();
    }
  );

  it('does not silently upgrade a historical destination schema because an option was injected into the draft', async () => {
    const { editor } = mountEditor();
    await flushPromises();
    await editor.edit(editor.items.value[0]);
    editor.draft.value.notify_owner = true;
    await flushPromises();
    editor.reviewed.value = true;
    expect(editor.canSave.value).toBe(false);
    expect(editor.draft.value).not.toHaveProperty('destination_schema_version');
    await editor.save();
    expect(API.saveEndingRule).not.toHaveBeenCalled();
  });
});
