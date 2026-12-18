import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, h } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import jrcAiAPI from 'dashboard/api/jrcAi';
import ProviderSpeechConfiguration from './ProviderSpeechConfiguration.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcAi', () => ({
  default: { configureSpeech: vi.fn(), provider: vi.fn() },
}));
enableAutoUnmount(afterEach);

const dialog = defineComponent({
  setup(_props, { expose, slots }) {
    expose({ open: vi.fn() });
    return () => h('section', slots.default?.());
  },
});
const provider = () => ({
  id: 21,
  name: 'SYNTHETIC current account connection',
  default_model: 'SYNTHETIC chat model',
  settings: { preserved: { enabled: true } },
  speech_capabilities: {
    configuration_available: true,
    revision: 'a'.repeat(64),
    models: [
      { id: 'gpt-4o-mini-tts', instructions_supported: true },
      { id: 'tts-1', instructions_supported: false },
    ],
    supported_until: '2027-01-05',
    external_capability_homologated: false,
  },
});
const create = overrides =>
  mount(ProviderSpeechConfiguration, {
    props: { accountId: '1', provider: provider(), ...overrides },
    global: { stubs: { Dialog: dialog } },
  });
const prepare = async wrapper => {
  await wrapper.get('[data-speech-enabled]').setValue(true);
  await wrapper.get('[data-speech-model]').setValue('gpt-4o-mini-tts');
  await wrapper.get('[data-speech-reviewed]').setValue(true);
};
beforeEach(() => vi.resetAllMocks());

describe('explicit same-account provider speech configuration', () => {
  it('does not enable, select a model, mutate the provider or request generation on opening', () => {
    const original = provider();
    const wrapper = create({ provider: original });
    expect(wrapper.get('[data-speech-enabled]').element.checked).toBe(false);
    expect(wrapper.get('[data-speech-model]').element.value).toBe('');
    expect(
      wrapper.get('[data-speech-save]').attributes('disabled')
    ).toBeDefined();
    expect(original.settings).not.toHaveProperty('institutional_speech');
    expect(jrcAiAPI.configureSpeech).not.toHaveBeenCalled();
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER_SPEECH.NO_EXTERNAL_TEST'
    );
  });

  it('saves only the explicitly reviewed model and activation using the captured account and revision', async () => {
    jrcAiAPI.configureSpeech.mockResolvedValue({ data: provider() });
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(jrcAiAPI.configureSpeech).toHaveBeenCalledExactlyOnceWith(
      '21',
      {
        speech: { enabled: true, model: 'gpt-4o-mini-tts' },
        expected_revision: 'a'.repeat(64),
      },
      '1'
    );
    expect(wrapper.emitted('saved')).toHaveLength(1);
    expect(wrapper.props('provider').settings).not.toHaveProperty(
      'institutional_speech'
    );
  });

  it('requires an explicit supported model even when a chat default exists', async () => {
    const wrapper = create();
    await wrapper.get('[data-speech-enabled]').setValue(true);
    await wrapper.get('[data-speech-reviewed]').setValue(true);
    await wrapper.get('form').trigger('submit');
    expect(
      wrapper.get('[data-speech-save]').attributes('disabled')
    ).toBeDefined();
    expect(jrcAiAPI.configureSpeech).not.toHaveBeenCalled();
    expect(wrapper.get('[data-speech-model]').element.value).toBe('');
  });

  it('requires another review after the chosen model changes', async () => {
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('[data-speech-model]').setValue('tts-1');
    expect(wrapper.get('[data-speech-reviewed]').element.checked).toBe(false);
    await wrapper.get('form').trigger('submit');
    expect(jrcAiAPI.configureSpeech).not.toHaveBeenCalled();
  });

  it('does not advertise synthesis for an unsupported current provider', () => {
    const original = provider();
    original.speech_capabilities.configuration_available = false;
    original.speech_capabilities.models = [];
    const wrapper = create({ provider: original });
    expect(
      wrapper.get('[data-speech-enabled]').attributes('disabled')
    ).toBeDefined();
    expect(wrapper.get('[role="status"]').text()).toContain(
      'JRC_CONTACT_CENTER_SPEECH.UNAVAILABLE'
    );
    expect(jrcAiAPI.configureSpeech).not.toHaveBeenCalled();
  });

  it('allows an explicit disable without inventing another provider or retaining an implicit model', async () => {
    const original = provider();
    original.settings.institutional_speech = { enabled: true, model: 'tts-1' };
    jrcAiAPI.configureSpeech.mockResolvedValue({ data: provider() });
    const wrapper = create({ provider: original });
    await wrapper.get('[data-speech-enabled]').setValue(false);
    await wrapper.get('[data-speech-reviewed]').setValue(true);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(jrcAiAPI.configureSpeech).toHaveBeenCalledExactlyOnceWith(
      '21',
      {
        speech: { enabled: false, model: null },
        expected_revision: 'a'.repeat(64),
      },
      '1'
    );
    expect(original.settings.institutional_speech.enabled).toBe(true);
  });

  it('preserves choices after a failed write without reporting success', async () => {
    jrcAiAPI.configureSpeech.mockRejectedValue({ response: { status: 503 } });
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain(
      'JRC_CONTACT_CENTER_SPEECH.SAVE_FAILED'
    );
    expect(wrapper.get('[data-speech-enabled]').element.checked).toBe(true);
    expect(wrapper.get('[data-speech-model]').element.value).toBe(
      'gpt-4o-mini-tts'
    );
    expect(wrapper.emitted('saved')).toBeUndefined();
    expect(jrcAiAPI.configureSpeech).toHaveBeenCalledTimes(1);
  });

  it('blocks automatic conflict retry until the current state is explicitly reloaded and reviewed', async () => {
    jrcAiAPI.configureSpeech.mockRejectedValue({ response: { status: 409 } });
    const current = provider();
    current.speech_capabilities.revision = 'b'.repeat(64);
    jrcAiAPI.provider.mockResolvedValue({ data: current });
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    await wrapper.get('form').trigger('submit');
    expect(jrcAiAPI.configureSpeech).toHaveBeenCalledTimes(1);
    await wrapper.get('[data-speech-reload]').trigger('click');
    await flushPromises();
    expect(jrcAiAPI.provider).toHaveBeenCalledExactlyOnceWith('21', '1');
    expect(wrapper.get('[data-speech-reviewed]').element.checked).toBe(false);
    expect(
      wrapper.get('[data-speech-save]').attributes('disabled')
    ).toBeDefined();
  });

  it('preserves choices if reloading a conflict also fails', async () => {
    jrcAiAPI.configureSpeech.mockRejectedValue({ response: { status: 409 } });
    jrcAiAPI.provider.mockRejectedValue(new Error('SYNTHETIC no connection'));
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    await wrapper.get('[data-speech-reload]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain(
      'JRC_CONTACT_CENTER_SPEECH.RELOAD_FAILED'
    );
    expect(wrapper.get('[data-speech-model]').element.value).toBe(
      'gpt-4o-mini-tts'
    );
    expect(
      wrapper.get('[data-speech-save]').attributes('disabled')
    ).toBeDefined();
  });

  it('does not duplicate a pending configuration request', async () => {
    let finish;
    jrcAiAPI.configureSpeech.mockImplementation(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('form').trigger('submit');
    await wrapper.get('form').trigger('submit');
    expect(jrcAiAPI.configureSpeech).toHaveBeenCalledTimes(1);
    finish({ data: provider() });
    await flushPromises();
    expect(wrapper.emitted('saved')).toHaveLength(1);
  });

  it('closes on account change and ignores an old account response', async () => {
    let finish;
    jrcAiAPI.configureSpeech.mockImplementation(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('form').trigger('submit');
    await wrapper.setProps({ accountId: '2' });
    finish({ data: provider() });
    await flushPromises();
    expect(wrapper.emitted('close')).toHaveLength(1);
    expect(wrapper.emitted('saved')).toBeUndefined();
    expect(jrcAiAPI.configureSpeech.mock.calls[0][2]).toBe('1');
  });

  it('ignores a response after the configuration popup is destroyed', async () => {
    let finish;
    jrcAiAPI.configureSpeech.mockImplementation(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = create();
    await prepare(wrapper);
    await wrapper.get('form').trigger('submit');
    wrapper.unmount();
    finish({ data: provider() });
    await flushPromises();
    expect(wrapper.emitted('saved')).toBeUndefined();
  });

  it('cancels without saving or mutating the original account settings', async () => {
    const original = provider();
    const wrapper = create({ provider: original });
    await prepare(wrapper);
    await wrapper.get('[data-speech-cancel]').trigger('click');
    expect(wrapper.emitted('close')).toHaveLength(1);
    expect(wrapper.emitted('saved')).toBeUndefined();
    expect(original.settings).toEqual({ preserved: { enabled: true } });
    expect(jrcAiAPI.configureSpeech).not.toHaveBeenCalled();
  });
});
