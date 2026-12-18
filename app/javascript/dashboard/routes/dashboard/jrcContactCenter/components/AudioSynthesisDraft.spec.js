import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { computed, ref, shallowRef } from 'vue';
import { createI18n } from 'vue-i18n';
import messages from 'dashboard/i18n/locale/pt_BR/jrcContactCenterSynthesis.json';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { emitter } from 'shared/helpers/mitt';
import AudioSynthesisDraft from './AudioSynthesisDraft.vue';

const mocks = vi.hoisted(() => ({ draft: null }));
vi.mock('../composables/useAudioSynthesisDraft', () => ({
  useAudioSynthesisDraft: () => mocks.draft,
}));
const fixture = () =>
  mount(AudioSynthesisDraft, {
    props: {
      accountId: '1',
      unitId: '10',
      contextKey: 'SYNTHETIC scope',
      maxBytes: 100,
      disabled: false,
    },
    global: {
      plugins: [
        createI18n({
          legacy: false,
          locale: 'pt_BR',
          messages: { pt_BR: messages },
        }),
      ],
    },
  });
enableAutoUnmount(cleanup =>
  afterEach(() => {
    cleanup();
    vi.restoreAllMocks();
  })
);
beforeEach(() => {
  const configuration = shallowRef({
    voices: ['alloy', 'coral'],
    maximum_characters: 4096,
    speed_minimum: 0.25,
    speed_maximum: 4,
    instructions_supported: true,
    provider_id: '7',
    model: 'gpt-4o-mini-tts',
  });
  const busy = ref(false);
  mocks.draft = {
    configuration,
    receipt: shallowRef(null),
    text: ref('SYNTHETIC message'),
    voice: ref(''),
    speed: ref(1),
    instructions: ref(''),
    state: ref('idle'),
    error: ref(''),
    busy,
    previewUrl: ref(''),
    newAttemptReviewed: ref(false),
    uncertain: ref(false),
    canGenerate: computed(() => !busy.value),
    configure: vi.fn(),
    generate: vi.fn(),
    recover: vi.fn(),
    cancel: vi.fn(),
    previewFailed: vi.fn(),
  };
  vi.spyOn(HTMLMediaElement.prototype, 'pause').mockImplementation(() => {});
});

describe('institutional synthesis fields and native player integration (synthetic UI lifecycle only)', () => {
  it('loads configuration without generating or publishing on mount', () => {
    const wrapper = fixture();
    expect(mocks.draft.configure).toHaveBeenCalledOnce();
    expect(mocks.draft.generate).not.toHaveBeenCalled();
    expect(
      wrapper
        .findAll('[data-audio-synthesis-voice] option')
        .map(row => row.attributes('value'))
    ).toEqual(['', 'alloy', 'coral']);
    expect(
      wrapper.get('[data-audio-synthesis-text]').attributes('maxlength')
    ).toBe('4096');
    expect(wrapper.find('audio').exists()).toBe(false);
    expect(wrapper.get('h4').text()).toBe(
      messages.JRC_CONTACT_CENTER_SYNTHESIS.TITLE
    );
    expect(wrapper.get('[data-synthesis-character-count]').text()).toBe(
      '17 / 4096 caracteres'
    );
  });

  it('uses only capabilities declared by the selected provider', async () => {
    const wrapper = fixture();
    expect(wrapper.findAll('[data-synthesis-tone]')).toHaveLength(4);
    mocks.draft.configuration.value = {
      ...mocks.draft.configuration.value,
      instructions_supported: false,
    };
    await flushPromises();
    expect(wrapper.find('[data-audio-synthesis-instructions]').exists()).toBe(
      false
    );
    expect(wrapper.find('[data-synthesis-tone]').exists()).toBe(false);
  });

  it('preserves editable text and voice when generation reports an error', async () => {
    const wrapper = fixture();
    await wrapper.get('[data-audio-synthesis-voice]').setValue('coral');
    mocks.draft.error.value = 'GENERATION_ERROR';
    await flushPromises();
    expect(wrapper.get('[data-audio-synthesis-error]').text()).toContain(
      messages.JRC_CONTACT_CENTER_SYNTHESIS.GENERATION_ERROR
    );
    expect(wrapper.get('[data-audio-synthesis-text]').element.value).toBe(
      'SYNTHETIC message'
    );
    expect(mocks.draft.voice.value).toBe('coral');
  });

  it('disables generation and editing while the existing request is active', async () => {
    const wrapper = fixture();
    mocks.draft.busy.value = true;
    await flushPromises();
    expect(wrapper.get('fieldset').element.disabled).toBe(true);
    expect(
      wrapper.get('[data-generate-institutional-speech]').element.disabled
    ).toBe(true);
    expect(mocks.draft.generate).not.toHaveBeenCalled();
  });

  it('offers explicit recovery without automatically generating another version', async () => {
    mocks.draft.state.value = 'unknown';
    mocks.draft.uncertain.value = true;
    const wrapper = fixture();
    await wrapper.get('[data-recover-institutional-speech]').trigger('click');
    expect(mocks.draft.recover).toHaveBeenCalledOnce();
    expect(mocks.draft.generate).not.toHaveBeenCalled();
  });

  it('cooperates with the native shared player event and never autoplays the preview', async () => {
    const wrapper = fixture();
    mocks.draft.previewUrl.value = 'blob:SYNTHETIC voice';
    await flushPromises();
    const audio = wrapper.get('audio');
    expect(audio.attributes('autoplay')).toBeUndefined();
    audio.element.pause.mockClear();
    emitter.emit('pause_playing_audio', -1);
    expect(audio.element.pause).toHaveBeenCalledOnce();
    expect(audio.classes()).toContain('dark:[color-scheme:dark]');
  });

  it('invalidates the native selection when the preview cannot be reproduced', async () => {
    mocks.draft.previewUrl.value = 'blob:SYNTHETIC voice';
    const wrapper = fixture();
    await wrapper.get('audio').trigger('error');
    expect(mocks.draft.previewFailed).toHaveBeenCalledOnce();
  });
});
