import { flushPromises, mount } from '@vue/test-utils';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import API from 'dashboard/api/jrcContactCenter';
import RecordingPolicySetEditor from './RecordingPolicySetEditor.vue';
import { blankPolicyCriteria } from './recordingPolicySet';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    reviewRecordingPolicySet: vi.fn(),
    saveRecordingPolicySet: vi.fn(),
  },
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
const Button = {
  props: ['label', 'disabled', 'type', 'isLoading'],
  template: '<button :type="type" :disabled="disabled">{{ label }}</button>',
};
const initial = () => ({
  schema_version: 3,
  policies: [
    {
      id: '11111111-1111-4111-8111-111111111111',
      name: 'SYNTHETIC policy',
      priority: 0,
      active: true,
      mode: 'on_demand',
      notice: '',
      retention_days: null,
      criteria: blankPolicyCriteria(),
      whole_unit_confirmed: true,
    },
  ],
});
const response = input => ({
  account_id: '1',
  unit_id: '7',
  revision: 'a'.repeat(64),
  applied: false,
  provider_state: 'not_verified',
  persisted: false,
  expected_context: 'b'.repeat(64),
  summary: {
    priority_order: 'lower_first',
    priority_ties: 'blocked',
    between_categories: 'AND',
    within_category: 'OR',
    unit_id: '7',
  },
  selection: null,
  draft: {
    ...input.recording_policy_draft,
    criteria_revision: 'c'.repeat(64),
    scope_snapshot: { account_id: '1', unit_id: '7' },
  },
});
const create = (props = {}) =>
  mount(RecordingPolicySetEditor, {
    props: {
      accountId: '1',
      unitId: '7',
      unitName: 'SYNTHETIC unit',
      revision: 'a'.repeat(64),
      initialDraft: initial(),
      ...props,
    },
    global: { stubs: { Button, RecordingPolicyCriteriaPicker: true } },
  });
const prepare = async wrapper => {
  await wrapper.get('[data-policy-confirm-unit]').setValue(true);
  await wrapper.get('[data-review-policy-set]').trigger('click');
  await flushPromises();
};

describe('Reviewed native recording policy editor', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    API.reviewRecordingPolicySet.mockImplementation(
      async (_account, _unit, input) => ({ data: response(input) })
    );
    API.saveRecordingPolicySet.mockImplementation(
      async (_account, _unit, input) => ({
        data: { ...response(input), revision: 'd'.repeat(64) },
      })
    );
  });

  it('requires fresh explicit consent and successful review before enabling save', async () => {
    const wrapper = create();
    expect(
      wrapper.get('[data-review-policy-set]').attributes('disabled')
    ).toBeDefined();
    expect(
      wrapper.get('[data-save-policy-set]').attributes('disabled')
    ).toBeDefined();
    await prepare(wrapper);
    expect(API.reviewRecordingPolicySet).toHaveBeenCalledTimes(1);
    expect(
      wrapper.get('[data-save-policy-set]').attributes('disabled')
    ).toBeUndefined();
    expect(API.saveRecordingPolicySet).not.toHaveBeenCalled();
  });

  it('invalidates a completed review whenever an input changes', async () => {
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('[data-policy-priority]').setValue('-1');
    expect(wrapper.find('[data-recording-policy-set-review]').exists()).toBe(
      false
    );
    expect(
      wrapper.get('[data-save-policy-set]').attributes('disabled')
    ).toBeDefined();
  });

  it('saves only the reviewed native payload once and verifies the returned identity', async () => {
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('[data-save-policy-set]').trigger('click');
    await wrapper.get('[data-save-policy-set]').trigger('click');
    await flushPromises();
    expect(API.saveRecordingPolicySet).toHaveBeenCalledTimes(1);
    expect(API.saveRecordingPolicySet.mock.calls[0][2]).toMatchObject({
      expected_revision: 'a'.repeat(64),
      expected_context: 'b'.repeat(64),
      recording_policy_draft: {
        schema_version: 3,
        policies: [{ priority: 0 }],
      },
    });
    expect(wrapper.emitted('saved')).toHaveLength(1);
    expect(
      wrapper.get('[data-save-policy-set]').attributes('disabled')
    ).toBeDefined();
  });

  it('preserves content and blocks blind retry after an unknown save result', async () => {
    API.saveRecordingPolicySet.mockRejectedValue(
      new Error('SYNTHETIC lost response')
    );
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('[data-save-policy-set]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain('UNKNOWN_RESULT');
    expect(wrapper.get('[data-policy-name]').element.value).toBe(
      'SYNTHETIC policy'
    );
    expect(
      wrapper.get('[data-save-policy-set]').attributes('disabled')
    ).toBeDefined();
    expect(
      wrapper.get('[data-review-policy-set]').attributes('disabled')
    ).toBeDefined();
    expect(wrapper.emitted('saved')).toBeUndefined();
  });

  it('shows priority conflicts without making a save or discarding the draft', async () => {
    API.reviewRecordingPolicySet.mockRejectedValue({
      response: {
        status: 409,
        data: { error: 'recording_policy_priority_conflict' },
      },
    });
    const wrapper = create();
    await prepare(wrapper);
    expect(wrapper.get('[role="alert"]').text()).toContain('PRIORITY_CONFLICT');
    expect(wrapper.get('[data-policy-name]').element.value).toBe(
      'SYNTHETIC policy'
    );
    expect(API.saveRecordingPolicySet).not.toHaveBeenCalled();
  });

  it('rejects a foreign account response and never enables saving its content', async () => {
    API.reviewRecordingPolicySet.mockImplementation(
      async (_account, _unit, input) => ({
        data: { ...response(input), account_id: '2' },
      })
    );
    const wrapper = create();
    await prepare(wrapper);
    expect(wrapper.get('[role="alert"]').exists()).toBe(true);
    expect(
      wrapper.get('[data-save-policy-set]').attributes('disabled')
    ).toBeDefined();
    expect(API.saveRecordingPolicySet).not.toHaveBeenCalled();
  });

  it('emits denial on current authority revocation rather than granting administrator access', async () => {
    API.reviewRecordingPolicySet.mockRejectedValue({
      response: { status: 401 },
    });
    const wrapper = create();
    await prepare(wrapper);
    expect(wrapper.emitted('denied')).toHaveLength(1);
    expect(API.saveRecordingPolicySet).not.toHaveBeenCalled();
  });
  it('does not grant directory access or upgrade the schema for a configure-only operator', async () => {
    const wrapper = create();
    expect(
      wrapper.get('[data-enable-policy-companies]').attributes('disabled')
    ).toBeDefined();
    await prepare(wrapper);
    expect(
      API.reviewRecordingPolicySet.mock.calls[0][2].recording_policy_draft
        .schema_version
    ).toBe(3);
    expect(
      API.reviewRecordingPolicySet.mock.calls[0][2].recording_policy_draft
        .policies[0].criteria
    ).not.toHaveProperty('company_ids');
  });

  it('requires an explicit client upgrade and invalidates prior consent before reviewing client criteria', async () => {
    const wrapper = create({ companyAllowed: true });
    await prepare(wrapper);
    await wrapper.get('[data-enable-policy-companies]').trigger('click');
    expect(wrapper.find('[data-recording-policy-set-review]').exists()).toBe(
      false
    );
    expect(
      wrapper.get('[data-save-policy-set]').attributes('disabled')
    ).toBeDefined();
    const pickers = wrapper.findAllComponents({
      name: 'RecordingPolicyCriteriaPicker',
    });
    const clients = pickers.filter(
      picker => picker.props('category') === 'company_ids'
    );
    expect(clients).toHaveLength(2);
    clients[0].vm.$emit('update:selected', ['41']);
    await flushPromises();
    await wrapper.get('[data-review-policy-set]').trigger('click');
    await flushPromises();
    const value =
      API.reviewRecordingPolicySet.mock.calls.at(-1)[2].recording_policy_draft;
    expect(value.schema_version).toBe(4);
    expect(value.policies[0]).toMatchObject({
      criteria: { company_ids: ['41'] },
      whole_unit_confirmed: false,
    });
  });

  it('rejects a late preview whose selected customer changed while the request was pending', async () => {
    const wrapper = create({ companyAllowed: true });
    await wrapper.get('[data-enable-policy-companies]').trigger('click');
    const pickers = wrapper.findAllComponents({
      name: 'RecordingPolicyCriteriaPicker',
    });
    const clients = pickers.filter(
      picker => picker.props('category') === 'company_ids'
    );
    clients[0].vm.$emit('update:selected', ['41']);
    clients[1].vm.$emit('update:selected', ['41']);
    await flushPromises();
    let finish;
    API.reviewRecordingPolicySet.mockImplementationOnce(
      (_a, _u, input) =>
        new Promise(resolve => {
          finish = () =>
            resolve({
              data: {
                ...response(input),
                selection: { applied: false, provider_state: 'not_verified' },
              },
            });
        })
    );
    await wrapper.get('[data-review-policy-set]').trigger('click');
    clients[1].vm.$emit('update:selected', ['42']);
    finish();
    await flushPromises();
    expect(
      wrapper.get('[data-save-policy-set]').attributes('disabled')
    ).toBeDefined();
    expect(API.saveRecordingPolicySet).not.toHaveBeenCalled();
  });
});
