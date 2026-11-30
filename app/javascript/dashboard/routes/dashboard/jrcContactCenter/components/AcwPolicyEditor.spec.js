import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import AcwPolicyEditor from './AcwPolicyEditor.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { acwPolicy: vi.fn(), updateAcwPolicy: vi.fn() },
}));
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.clearAllMocks();
  API.acwPolicy.mockResolvedValue({
    data: {
      item: { limits: { voice: 180, whatsapp: 180 }, voice_required: true },
    },
  });
  API.updateAcwPolicy.mockResolvedValue({
    data: {
      item: { limits: { voice: 180, whatsapp: 180 }, voice_required: false },
    },
  });
});
describe('company voice tabulation policy', () => {
  it('recovers a failed initial read explicitly without writing policy or duplicating the retry', async () => {
    API.acwPolicy.mockRejectedValueOnce({ response: { status: 503 } });
    const wrapper = mount(AcwPolicyEditor, { props: { accountId: 1 } });
    await flushPromises();
    expect(wrapper.find('form').exists()).toBe(false);
    expect(wrapper.get('[role="alert"]').exists()).toBe(true);
    const retry = wrapper.get('[data-retry-acw-policy]');
    await Promise.all([retry.trigger('click'), retry.trigger('click')]);
    await flushPromises();
    expect(API.acwPolicy).toHaveBeenCalledTimes(2);
    expect(API.acwPolicy).toHaveBeenLastCalledWith(1);
    expect(API.updateAcwPolicy).not.toHaveBeenCalled();
    expect(
      wrapper.findAll('input[type="number"]').map(input => input.element.value)
    ).toEqual(['180', '180']);
    expect(wrapper.find('[data-retry-acw-policy]').exists()).toBe(false);
    expect(wrapper.find('[role="alert"]').exists()).toBe(false);
  });

  it('removes read recovery when the retry reports revoked access', async () => {
    API.acwPolicy.mockRejectedValueOnce({ response: { status: 503 } });
    API.acwPolicy.mockRejectedValueOnce({ response: { status: 403 } });
    const wrapper = mount(AcwPolicyEditor, { props: { accountId: 1 } });
    await flushPromises();
    await wrapper.get('[data-retry-acw-policy]').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-retry-acw-policy]').exists()).toBe(false);
    expect(wrapper.find('form').exists()).toBe(false);
    expect(wrapper.get('[role="alert"]').exists()).toBe(true);
    expect(API.updateAcwPolicy).not.toHaveBeenCalled();
  });

  it('ignores an old retry response after changing account and saves only the current account policy', async () => {
    let finish;
    API.acwPolicy.mockRejectedValueOnce({ response: { status: 503 } });
    API.acwPolicy.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    API.acwPolicy.mockResolvedValueOnce({
      data: {
        item: { limits: { voice: 300, whatsapp: 240 }, voice_required: false },
      },
    });
    const wrapper = mount(AcwPolicyEditor, { props: { accountId: 1 } });
    await flushPromises();
    await wrapper.get('[data-retry-acw-policy]').trigger('click');
    await wrapper.setProps({ accountId: 2 });
    await flushPromises();
    finish({
      data: {
        item: { limits: { voice: 120, whatsapp: 120 }, voice_required: true },
      },
    });
    await flushPromises();
    expect(
      wrapper.findAll('input[type="number"]').map(input => input.element.value)
    ).toEqual(['300', '240']);
    expect(
      wrapper.get('[data-voice-tabulation-required]').element.checked
    ).toBe(false);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(API.updateAcwPolicy).toHaveBeenCalledWith(
      2,
      { voice: 300, whatsapp: 240 },
      { voice_required: false }
    );
  });

  it('keeps a failed save draft editable without offering a read that would discard it', async () => {
    API.updateAcwPolicy.mockRejectedValueOnce({ response: { status: 503 } });
    const wrapper = mount(AcwPolicyEditor, { props: { accountId: 1 } });
    await flushPromises();
    await wrapper.findAll('input[type="number"]')[0].setValue(240);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(wrapper.get('[role="alert"]').exists()).toBe(true);
    expect(wrapper.find('[data-retry-acw-policy]').exists()).toBe(false);
    expect(wrapper.findAll('input[type="number"]')[0].element.value).toBe(
      '240'
    );
    expect(API.acwPolicy).toHaveBeenCalledTimes(1);
  });

  it('persists optional voice tabulation without changing WhatsApp limits', async () => {
    const wrapper = mount(AcwPolicyEditor, { props: { accountId: 1 } });
    await flushPromises();
    await wrapper.get('[data-voice-tabulation-required]').setValue(false);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(API.updateAcwPolicy).toHaveBeenCalledWith(
      1,
      { voice: 180, whatsapp: 180 },
      { voice_required: false }
    );
    expect(
      wrapper.get('[data-voice-tabulation-required]').element.checked
    ).toBe(false);
  });
  it('keeps older APIs usable without inventing a supported policy setting', async () => {
    API.acwPolicy.mockResolvedValueOnce({
      data: { item: { limits: { voice: 180, whatsapp: 180 } } },
    });
    const wrapper = mount(AcwPolicyEditor, { props: { accountId: 1 } });
    await flushPromises();
    expect(wrapper.find('[data-voice-tabulation-required]').exists()).toBe(
      false
    );
    await wrapper.get('form').trigger('submit');
    expect(API.updateAcwPolicy).toHaveBeenCalledWith(
      1,
      { voice: 180, whatsapp: 180 },
      {}
    );
  });
});

describe('global ACW revision', () => {
  const item = (revision, voice = 180) => ({
    id: '1',
    revision,
    limits: { voice, whatsapp: 180 },
    voice_required: false,
  });
  it('sends the loaded revision and keeps the exact draft until explicit review after a conflict', async () => {
    API.acwPolicy.mockResolvedValueOnce({
      data: { item: item('a'.repeat(64)) },
    });
    API.acwPolicy.mockResolvedValueOnce({
      data: { item: item('b'.repeat(64), 300) },
    });
    API.updateAcwPolicy.mockRejectedValueOnce({
      response: { data: { error: 'stale_configuration_revision' } },
    });
    const wrapper = mount(AcwPolicyEditor, { props: { accountId: 1 } });
    await flushPromises();
    await wrapper.findAll('input[type="number"]')[0].setValue(240);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(API.updateAcwPolicy).toHaveBeenCalledWith(
      1,
      { voice: 240, whatsapp: 180 },
      { voice_required: false, expected_revision: 'a'.repeat(64) }
    );
    expect(wrapper.get('[data-save-acw-policy]').element.disabled).toBe(true);
    await wrapper.get('[data-configuration-conflict] button').trigger('click');
    await flushPromises();
    expect(API.acwPolicy).toHaveBeenLastCalledWith('1');
    expect(wrapper.findAll('input[type="number"]')[0].element.value).toBe(
      '240'
    );
    expect(wrapper.get('[data-configuration-latest]').text()).toContain('300');
    expect(wrapper.get('[data-save-acw-policy]').element.disabled).toBe(true);
    await wrapper.get('[data-configuration-review]').setValue(true);
    expect(wrapper.get('[data-save-acw-policy]').element.disabled).toBe(false);
    await wrapper.findAll('input[type="number"]')[0].setValue(250);
    expect(wrapper.get('[data-save-acw-policy]').element.disabled).toBe(true);
    await wrapper.get('[data-configuration-review]').setValue(true);
    await wrapper.get('form').trigger('submit');
    expect(API.updateAcwPolicy).toHaveBeenLastCalledWith(
      1,
      { voice: 250, whatsapp: 180 },
      { voice_required: false, expected_revision: 'b'.repeat(64) }
    );
  });
  it('blocks a malformed current snapshot rather than using the compatibility omission', async () => {
    API.acwPolicy.mockResolvedValueOnce({ data: { item: item('') } });
    const wrapper = mount(AcwPolicyEditor, { props: { accountId: 1 } });
    await flushPromises();
    expect(wrapper.get('[data-save-acw-policy]').element.disabled).toBe(true);
    await wrapper.get('form').trigger('submit');
    expect(API.updateAcwPolicy).not.toHaveBeenCalled();
  });
  it('preserves the input and blocks retry when a fresh read is denied', async () => {
    API.acwPolicy.mockResolvedValueOnce({
      data: { item: item('a'.repeat(64)) },
    });
    API.acwPolicy.mockRejectedValueOnce({ response: { status: 401 } });
    API.updateAcwPolicy.mockRejectedValueOnce({
      response: { data: { error: 'stale_configuration_revision' } },
    });
    const wrapper = mount(AcwPolicyEditor, { props: { accountId: 1 } });
    await flushPromises();
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    await wrapper.get('[data-configuration-conflict] button').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-save-acw-policy]').element.disabled).toBe(true);
    expect(wrapper.find('[data-configuration-review]').exists()).toBe(false);
    expect(wrapper.findAll('input[type="number"]')[0].element.value).toBe(
      '180'
    );
    expect(wrapper.get('[data-configuration-conflict]').text()).toContain(
      'JRC_CONTACT_CENTER.COMMON.ERROR'
    );
  });
});
