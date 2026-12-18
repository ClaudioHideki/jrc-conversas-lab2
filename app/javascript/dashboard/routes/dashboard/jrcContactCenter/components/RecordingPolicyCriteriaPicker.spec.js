import { flushPromises, mount } from '@vue/test-utils';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import API from 'dashboard/api/jrcContactCenter';
import RecordingPolicyCriteriaPicker from './RecordingPolicyCriteriaPicker.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { queues: vi.fn(), recordingPolicyCriteria: vi.fn() },
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
const Button = {
  props: ['label', 'disabled', 'type'],
  template: '<button :type="type" :disabled="disabled">{{ label }}</button>',
};
const page = (unit = '7', account = '1') => ({
  data: {
    account_id: account,
    category: 'team_ids',
    items: [
      {
        id: '11',
        unit_id: unit,
        name: 'SYNTHETIC allowed',
        eligible: true,
      },
    ],
    meta: { page: 1, per_page: 20, pages: 1 },
  },
});
const create = (props = {}) =>
  mount(RecordingPolicyCriteriaPicker, {
    props: {
      accountId: '1',
      unitId: '7',
      category: 'team_ids',
      selected: [],
      ...props,
    },
    global: { stubs: { Button } },
  });

describe('Scoped native policy criterion picker', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    API.queues.mockResolvedValue(page());
    API.recordingPolicyCriteria.mockResolvedValue(page());
  });

  it('uses the native unit catalog and emits OR values without mutating its prop', async () => {
    const selected = [];
    const wrapper = create({ selected });
    await flushPromises();
    expect(API.recordingPolicyCriteria.mock.calls[0].slice(0, 3)).toEqual([
      '1',
      '7',
      { page: 1, q: '', category: 'team_ids' },
    ]);
    await wrapper.get('input[type="checkbox"]').setValue(true);
    expect(wrapper.emitted('update:selected')[0]).toEqual([['11']]);
    expect(selected).toEqual([]);
  });

  it('rejects another unit without rendering its names', async () => {
    API.recordingPolicyCriteria.mockResolvedValue(page('8'));
    const wrapper = create();
    await flushPromises();
    expect(wrapper.find('[role="alert"]').exists()).toBe(true);
    expect(wrapper.text()).not.toContain('SYNTHETIC allowed');
    expect(wrapper.find('input[type="checkbox"]').exists()).toBe(false);
  });

  it('discards a late former-unit response after navigation', async () => {
    let resolvePrevious;
    API.recordingPolicyCriteria.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolvePrevious = resolve;
        })
    );
    const wrapper = create();
    await flushPromises();
    API.recordingPolicyCriteria.mockResolvedValue(page('8'));
    await wrapper.setProps({ unitId: '8' });
    await flushPromises();
    resolvePrevious({
      data: {
        ...page().data,
        items: [
          {
            id: '99',
            unit_id: '7',
            name: 'SYNTHETIC old secret',
          },
        ],
      },
    });
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC old secret');
    expect(wrapper.text()).toContain('SYNTHETIC allowed');
    expect(wrapper.find('[role="alert"]').exists()).toBe(false);
  });

  it('emits current denial without showing cached references', async () => {
    API.recordingPolicyCriteria.mockRejectedValue({
      response: { status: 401 },
    });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.emitted('denied')).toHaveLength(1);
    expect(wrapper.find('input[type="checkbox"]').exists()).toBe(false);
  });
  it('uses the existing customer directory projection only for the explicit client category', async () => {
    const value = page();
    value.data.category = 'company_ids';
    API.recordingPolicyCriteria.mockResolvedValue(value);
    const wrapper = create({ category: 'company_ids' });
    await flushPromises();
    expect(API.recordingPolicyCriteria.mock.calls[0][2]).toEqual({
      page: 1,
      q: '',
      category: 'company_ids',
    });
    expect(wrapper.get('h4').text()).toContain('COMPANIES');
    expect(wrapper.text()).toContain('SYNTHETIC allowed');
    await wrapper.get('input[type="checkbox"]').setValue(true);
    expect(wrapper.emitted('update:selected')[0]).toEqual([['11']]);
  });

  it('rejects a team result returned for a client lookup without rendering its names', async () => {
    const wrapper = create({ category: 'company_ids' });
    await flushPromises();
    expect(wrapper.get('[role="alert"]').exists()).toBe(true);
    expect(wrapper.text()).not.toContain('SYNTHETIC allowed');
    expect(wrapper.find('input[type="checkbox"]').exists()).toBe(false);
  });
});
