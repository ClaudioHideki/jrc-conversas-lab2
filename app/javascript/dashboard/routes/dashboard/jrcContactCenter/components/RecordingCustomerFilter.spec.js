import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { ref } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import RecordingCustomerFilter from './RecordingCustomerFilter.vue';

const mocks = vi.hoisted(() => ({ master: null }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('../../jrcCustomers/useCustomerMaster', () => ({
  useCustomerMaster: () => mocks.master,
}));
let wrapper;
const render = async (props = {}) => {
  wrapper = mount(RecordingCustomerFilter, {
    props: { accountId: '1', modelValue: '33', ...props },
    global: {
      stubs: {
        CompanyPicker: {
          name: 'CompanyPicker',
          props: ['modelValue', 'disabled'],
          emits: ['update:modelValue'],
          template: '<div data-native-company-picker />',
        },
        ContactPicker: {
          name: 'ContactPicker',
          props: ['modelValue', 'disabled'],
          emits: ['update:modelValue'],
          template: '<div data-native-customer-picker />',
        },
      },
    },
  });
  await flushPromises();
};
beforeEach(() => {
  mocks.master = {
    accountId: ref(1),
    canAccess: ref(true),
    identity: ref('SYNTHETIC authorized native directory'),
  };
});
afterEach(() => wrapper?.unmount());

it('reuses the native directory picker for the selected customer without nesting another form', async () => {
  await render();
  expect(wrapper.get('legend').text()).toBe(
    'JRC_CONTACT_CENTER.VISUAL.CLIENTE'
  );
  expect(wrapper.find('form').exists()).toBe(false);
  expect(wrapper.getComponent({ name: 'ContactPicker' }).props()).toMatchObject(
    {
      modelValue: '33',
      disabled: false,
    }
  );
});

it('emits an explicit selected customer and an explicit clear for the existing apply action', async () => {
  await render();
  const picker = wrapper.getComponent({ name: 'ContactPicker' });
  picker.vm.$emit('update:modelValue', 44);
  picker.vm.$emit('update:modelValue', null);
  expect(wrapper.emitted('update:modelValue')).toEqual([['44'], ['']]);
  await wrapper.setProps({ kind: 'company' });
  await flushPromises();
  const company = wrapper.getComponent({ name: 'CompanyPicker' });
  expect(wrapper.findComponent({ name: 'ContactPicker' }).exists()).toBe(false);
  expect(wrapper.get('legend').text()).toBe(
    'JRC_CONTACT_CENTER.RECORDINGS.CUSTOMER_COMPANY'
  );
  company.vm.$emit('update:modelValue', 55);
  company.vm.$emit('update:modelValue', null);
  expect(wrapper.emitted('update:modelValue').slice(-2)).toEqual([
    ['55'],
    [''],
  ]);
});

it('does not open the picker without current native directory access', async () => {
  mocks.master.canAccess.value = false;
  await render();
  expect(wrapper.findComponent({ name: 'ContactPicker' }).exists()).toBe(false);
  expect(wrapper.emitted('update:modelValue')).toBeUndefined();
});

it('does not borrow an authorized directory from a different account', async () => {
  await render({ accountId: '2' });
  expect(wrapper.findComponent({ name: 'ContactPicker' }).exists()).toBe(false);
});

it('unmounts former private lookup state when access is withdrawn without clearing the active server filter', async () => {
  await render({ kind: 'company' });
  const picker = wrapper.getComponent({ name: 'CompanyPicker' });
  mocks.master.canAccess.value = false;
  await flushPromises();
  expect(wrapper.findComponent({ name: 'ContactPicker' }).exists()).toBe(false);
  picker.vm.$emit('update:modelValue', 44);
  expect(wrapper.emitted('update:modelValue')).toBeUndefined();
  expect(wrapper.findComponent({ name: 'CompanyPicker' }).exists()).toBe(false);
  expect(wrapper.props('modelValue')).toBe('33');
});

it('remounts the native lookup after a profile change so old responses cannot restore its selected name', async () => {
  await render();
  const picker = wrapper.getComponent({ name: 'ContactPicker' }).vm;
  mocks.master.identity.value = 'SYNTHETIC newly scoped profile';
  await flushPromises();
  expect(wrapper.getComponent({ name: 'ContactPicker' }).vm).not.toBe(picker);
  expect(wrapper.emitted('update:modelValue')).toBeUndefined();
});

it('prevents filter changes while a recording request is pending', async () => {
  await render({ disabled: true });
  const picker = wrapper.getComponent({ name: 'ContactPicker' });
  expect(picker.props('disabled')).toBe(true);
  picker.vm.$emit('update:modelValue', 44);
  expect(wrapper.emitted('update:modelValue')).toBeUndefined();
});
