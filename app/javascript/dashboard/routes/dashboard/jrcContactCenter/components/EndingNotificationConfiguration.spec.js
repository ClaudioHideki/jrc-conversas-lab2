import { afterEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, mount } from '@vue/test-utils';
import EndingNotificationConfiguration from './EndingNotificationConfiguration.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
enableAutoUnmount(afterEach);
const create = props =>
  mount(EndingNotificationConfiguration, {
    props: {
      value: null,
      timing: 'SYNTHETIC call ending',
      mode: 'SYNTHETIC explicit confirmation',
      destinations: ['SYNTHETIC native Task'],
      ...props,
    },
  });

describe('native ending notification destination configuration', () => {
  it('does not create an option or a recipient directory merely by opening the popup', () => {
    const wrapper = create();
    expect(wrapper.get('[data-ending-notify-owner]').element.checked).toBe(
      false
    );
    expect(
      wrapper.get('[data-ending-notification-apply]').attributes('disabled')
    ).toBeDefined();
    expect(wrapper.props('value')).toBeNull();
    expect(wrapper.emitted('save')).toBeUndefined();
    expect(wrapper.find('select').exists()).toBe(false);
    expect(wrapper.text()).toContain('SYNTHETIC call ending');
    expect(wrapper.text()).toContain('SYNTHETIC native Task');
  });

  it('applies only the explicitly reviewed local true without persisting or changing destinations', async () => {
    const wrapper = create();
    await wrapper.get('[data-ending-notify-owner]').setValue(true);
    await wrapper.get('[data-ending-notification-apply]').trigger('click');
    expect(wrapper.emitted('save')).toBeUndefined();
    await wrapper.get('[data-ending-notification-reviewed]').setValue(true);
    await wrapper.get('[data-ending-notification-apply]').trigger('click');
    expect(wrapper.emitted('save')).toEqual([[true]]);
    expect(wrapper.props('value')).toBeNull();
    expect(wrapper.props('destinations')).toEqual(['SYNTHETIC native Task']);
  });

  it('preserves explicit false rather than treating it as missing configuration', async () => {
    const wrapper = create({ value: false });
    await wrapper.get('[data-ending-notification-reviewed]').setValue(true);
    await wrapper.get('[data-ending-notification-apply]').trigger('click');
    expect(wrapper.emitted('save')).toEqual([[false]]);
    expect(wrapper.props('value')).toBe(false);
  });

  it('cancels without mutating the original option or emitting a save', async () => {
    const wrapper = create({ value: true });
    await wrapper.get('[data-ending-notify-owner]').setValue(false);
    await wrapper.get('[data-ending-notification-cancel]').trigger('click');
    expect(wrapper.emitted('cancel')).toHaveLength(1);
    expect(wrapper.emitted('save')).toBeUndefined();
    expect(wrapper.props('value')).toBe(true);
  });

  it('invalidates the local review if the notification choice changes after confirmation', async () => {
    const wrapper = create({ value: true });
    await wrapper.get('[data-ending-notification-reviewed]').setValue(true);
    await wrapper.get('[data-ending-notify-owner]').setValue(false);
    expect(
      wrapper.get('[data-ending-notification-reviewed]').element.checked
    ).toBe(false);
    expect(
      wrapper.get('[data-ending-notification-apply]').attributes('disabled')
    ).toBeDefined();
    expect(wrapper.emitted('save')).toBeUndefined();
  });

  it('does not apply when editing is locked or the list of native destinations has become empty', async () => {
    const wrapper = create();
    await wrapper.get('[data-ending-notification-reviewed]').setValue(true);
    await wrapper.setProps({ destinations: [] });
    expect(
      wrapper.get('[data-ending-notification-apply]').attributes('disabled')
    ).toBeDefined();
    await wrapper.setProps({
      destinations: ['SYNTHETIC native Task'],
      disabled: true,
    });
    expect(
      wrapper.get('[data-ending-notify-owner]').attributes('disabled')
    ).toBeDefined();
    expect(
      wrapper.get('[data-ending-notification-apply]').attributes('disabled')
    ).toBeDefined();
    expect(wrapper.emitted('save')).toBeUndefined();
  });
});
