import { afterEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, mount } from '@vue/test-utils';
import EndingNicoConfiguration from './EndingNicoConfiguration.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/components-next/dialog/Dialog.vue', async () => {
  const { defineComponent, h } = await import('vue');
  return {
    default: defineComponent({
      setup(_, { slots, expose }) {
        expose({ open: vi.fn() });
        return () => h('section', [slots.default?.(), slots.footer?.()]);
      },
    }),
  };
});
enableAutoUnmount(afterEach);
const create = props => mount(EndingNicoConfiguration, {
  props: { configured: false, available: true, active: true, ...props },
});

describe('native Nico ending destination configuration', () => {
  it('does not imply a destination or execution by opening the native popup', () => {
    const wrapper = create();
    expect(wrapper.get('[data-ending-nico-reviewed]').element.checked).toBe(false);
    expect(wrapper.get('[data-ending-nico-apply]').attributes('disabled')).toBeDefined();
    expect(wrapper.emitted('save')).toBeUndefined();
    expect(wrapper.find('select, textarea, input[type="text"]').exists()).toBe(false);
  });

  it('applies only an explicitly reviewed selection with no provider or actor override', async () => {
    const wrapper = create();
    await wrapper.get('[data-ending-nico-reviewed]').setValue(true);
    await wrapper.get('[data-ending-nico-apply]').trigger('click');
    expect(wrapper.emitted('save')).toEqual([[]]);
    expect(wrapper.props('configured')).toBe(false);
  });

  it('can prepare an inactive draft while provider setup is pending without activating it', async () => {
    const wrapper = create({ active: false, available: false });
    expect(wrapper.get('[role="alert"]').text()).toContain('NICO_UNAVAILABLE');
    await wrapper.get('[data-ending-nico-reviewed]').setValue(true);
    await wrapper.get('[data-ending-nico-apply]').trigger('click');
    expect(wrapper.emitted('save')).toEqual([[]]);
    expect(wrapper.props('active')).toBe(false);
  });

  it('blocks active selection when the provider is unavailable but permits removing the existing destination', async () => {
    const wrapper = create({ available: false, configured: true });
    expect(wrapper.get('[data-ending-nico-reviewed]').attributes('disabled')).toBeDefined();
    expect(wrapper.get('[data-ending-nico-apply]').attributes('disabled')).toBeDefined();
    await wrapper.get('[data-ending-nico-remove]').trigger('click');
    expect(wrapper.emitted('remove')).toEqual([[]]);
    expect(wrapper.emitted('save')).toBeUndefined();
  });

  it('cancels without applying or changing the original destination', async () => {
    const wrapper = create({ configured: true });
    await wrapper.get('[data-ending-nico-reviewed]').setValue(true);
    await wrapper.get('[data-ending-nico-cancel]').trigger('click');
    expect(wrapper.emitted('cancel')).toEqual([[]]);
    expect(wrapper.emitted('save')).toBeUndefined();
    expect(wrapper.props('configured')).toBe(true);
  });

  it('requires fresh review after availability or activation state changes', async () => {
    const wrapper = create();
    await wrapper.get('[data-ending-nico-reviewed]').setValue(true);
    await wrapper.setProps({ available: false });
    await wrapper.setProps({ available: true });
    expect(wrapper.get('[data-ending-nico-reviewed]').element.checked).toBe(false);
    expect(wrapper.get('[data-ending-nico-apply]').attributes('disabled')).toBeDefined();
    await wrapper.get('[data-ending-nico-reviewed]').setValue(true);
    await wrapper.setProps({ active: false });
    expect(wrapper.get('[data-ending-nico-reviewed]').element.checked).toBe(false);
  });

  it('preserves the existing rule during a locked operation', async () => {
    const wrapper = create({ configured: true, disabled: true });
    expect(wrapper.get('[data-ending-nico-apply]').attributes('disabled')).toBeDefined();
    expect(wrapper.get('[data-ending-nico-remove]').attributes('disabled')).toBeDefined();
    expect(wrapper.emitted('save')).toBeUndefined();
    expect(wrapper.emitted('remove')).toBeUndefined();
    expect(wrapper.props('configured')).toBe(true);
  });
});
