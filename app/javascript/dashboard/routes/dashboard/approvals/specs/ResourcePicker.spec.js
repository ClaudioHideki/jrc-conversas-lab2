import { beforeEach, describe, expect, it, vi } from 'vitest';
import { h, ref } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import { approvalClient } from 'dashboard/api/approvals';
import ResourcePicker from '../ResourcePicker.vue';

const state = vi.hoisted(() => ({ get: vi.fn() }));
vi.mock('dashboard/api/approvals', () => ({
  approvalClient: vi.fn(() => ({ get: state.get })),
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

beforeEach(() => {
  vi.clearAllMocks();
  state.get.mockResolvedValue({
    data: [{ id: 4, label: 'SYNTHETIC native queue' }],
    headers: { 'x-total-count': '50' },
  });
});

describe('native resource pagination inside an approval creation form', () => {
  it('changes pages without submitting the enclosing approval form', async () => {
    const submit = vi.fn(event => event.preventDefault());
    const wrapper = mount({
      render: () =>
        h('form', { onSubmit: submit }, [
          h(ResourcePicker, {
            accountId: 1,
            resourceKey: 'contact_center.queue_configuration',
          }),
        ]),
    });
    await flushPromises();
    const next = wrapper.get('button:last-child');
    expect(next.attributes('type')).toBe('button');
    next.element.click();
    await flushPromises();
    expect(approvalClient).toHaveBeenLastCalledWith(1);
    expect(state.get).toHaveBeenLastCalledWith('resources', {
      key: 'contact_center.queue_configuration',
      page: 2,
      per_page: 25,
    });
    const previous = wrapper.get('button:first-child');
    expect(previous.attributes('type')).toBe('button');
    previous.element.click();
    await flushPromises();
    expect(state.get).toHaveBeenLastCalledWith('resources', {
      key: 'contact_center.queue_configuration',
      page: 1,
      per_page: 25,
    });
    expect(submit).not.toHaveBeenCalled();
    expect(
      wrapper.findComponent(ResourcePicker).emitted('update:modelValue')
    ).toBeUndefined();
    wrapper.unmount();
  });
  it('clears the old selected resource before changing its page', async () => {
    state.get
      .mockResolvedValueOnce({
        data: [{ id: 4, label: 'SYNTHETIC first page' }],
        headers: { 'x-total-count': '50' },
      })
      .mockResolvedValueOnce({
        data: [{ id: 5, label: 'SYNTHETIC second page' }],
        headers: { 'x-total-count': '50' },
      });
    const selected = ref(4);
    const wrapper = mount({
      render: () =>
        h(ResourcePicker, {
          accountId: 1,
          resourceKey: 'contact_center.queue_configuration',
          modelValue: selected.value,
          'onUpdate:modelValue': value => {
            selected.value = value;
          },
        }),
    });
    await flushPromises();
    expect(wrapper.get('select').element.value).toBe('4');
    wrapper.get('button:last-child').element.click();
    await flushPromises();
    expect(selected.value).toBe('');
    expect(wrapper.get('select').element.value).toBe('');
    expect(wrapper.text()).toContain('SYNTHETIC second page');
    wrapper.unmount();
  });

  it('rejects a late old-scope page after the authority fingerprint changes', async () => {
    let complete;
    state.get
      .mockReturnValueOnce(
        new Promise(resolve => {
          complete = resolve;
        })
      )
      .mockResolvedValueOnce({
        data: [{ id: 5, label: 'SYNTHETIC new authorized scope' }],
        headers: { 'x-total-count': '1' },
      });
    const wrapper = mount(ResourcePicker, {
      props: {
        accountId: 1,
        resourceKey: 'contact_center.queue_configuration',
        authority: 'SYNTHETIC old scope',
        modelValue: 4,
      },
    });
    await wrapper.setProps({ authority: 'SYNTHETIC new scope' });
    await flushPromises();
    complete({
      data: [{ id: 4, label: 'SYNTHETIC old private scope' }],
      headers: { 'x-total-count': '50' },
    });
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC old private scope');
    expect(wrapper.text()).toContain('SYNTHETIC new authorized scope');
    expect(wrapper.emitted('update:modelValue').at(-1)).toEqual(['']);
    wrapper.unmount();
  });

  it('shows an error rather than a successful empty page for an invalid API response', async () => {
    state.get.mockResolvedValue({
      data: null,
      headers: { 'x-total-count': '50' },
    });
    const wrapper = mount(ResourcePicker, {
      props: {
        accountId: 1,
        resourceKey: 'contact_center.queue_configuration',
      },
    });
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain('loadError');
    expect(wrapper.findAll('button')).toHaveLength(0);
    expect(wrapper.findAll('option')).toHaveLength(1);
    wrapper.unmount();
  });
});
