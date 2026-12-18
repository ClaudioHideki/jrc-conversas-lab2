import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, h } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import { downloadFile } from '@chatwoot/utils';
import Player from 'dashboard/components-next/Calls/CallRecordingPlayer.vue';

vi.mock('@chatwoot/utils', () => ({ downloadFile: vi.fn() }));
vi.mock('dashboard/composables/emitter', () => ({ useEmitter: vi.fn() }));
vi.mock('shared/helpers/mitt', () => ({ emitter: { emit: vi.fn() } }));
const wrappers = [];
const Button = defineComponent({
  props: { label: { type: String, default: '' } },
  emits: ['click'],
  setup(props, { slots, emit }) {
    return () =>
      h('button', { type: 'button', onClick: () => emit('click') }, [
        slots.icon?.(),
        slots.default?.(),
        props.label,
      ]);
  },
});

const fixture = (props = {}) => {
  const wrapper = mount(Player, {
    props: { src: 'blob:synthetic-recording', ...props },
    global: { stubs: { Button, Icon: true } },
  });
  wrappers.push(wrapper);
  return wrapper;
};
beforeEach(() => {
  vi.clearAllMocks();
  vi.spyOn(HTMLMediaElement.prototype, 'play').mockResolvedValue();
  vi.spyOn(HTMLMediaElement.prototype, 'pause').mockImplementation(() => {});
});
afterEach(() => {
  wrappers.splice(0).forEach(wrapper => wrapper.unmount());
  vi.restoreAllMocks();
});

describe('reuse of the native recording player without implicit download authority', () => {
  it('preserves the existing default download control and flow for its current consumers', async () => {
    const wrapper = fixture();
    expect(wrapper.find('[data-native-recording-rewind]').exists()).toBe(false);
    expect(wrapper.find('[data-native-recording-forward]').exists()).toBe(
      false
    );
    await wrapper.get('[data-native-recording-download]').trigger('click');
    expect(downloadFile).toHaveBeenCalledWith({
      url: 'blob:synthetic-recording',
      type: 'audio',
    });
  });
  it('removes its local download shortcut when the scoped page uses a separately authorized endpoint', () => {
    const wrapper = fixture({ canDownload: false });
    expect(wrapper.find('[data-native-recording-download]').exists()).toBe(
      false
    );
    expect(wrapper.find('audio').exists()).toBe(true);
    expect(downloadFile).not.toHaveBeenCalled();
  });
  it('reports a native audio failure to the owning scoped page', async () => {
    const wrapper = fixture({ canDownload: false });
    await wrapper.get('audio').trigger('error');
    expect(wrapper.emitted('error')).toHaveLength(1);
    expect(downloadFile).not.toHaveBeenCalled();
  });
  it('handles a rejected play promise without unhandled errors or a false successful playing state', async () => {
    HTMLMediaElement.prototype.play.mockRejectedValueOnce(
      new Error('SYNTHETIC playback unavailable')
    );
    const wrapper = fixture({ canDownload: false });
    await wrapper.find('button').trigger('click');
    await flushPromises();
    expect(wrapper.emitted('error')).toHaveLength(1);
    expect(downloadFile).not.toHaveBeenCalled();
  });
  it('pauses only its own media element when the scoped selection is unmounted', () => {
    const wrapper = fixture({ canDownload: false });
    wrapper.unmount();
    expect(HTMLMediaElement.prototype.pause).toHaveBeenCalledOnce();
  });
  it('waits for explicit current authorization before starting sound and prevents duplicate pending requests', async () => {
    let resolve;
    const beforePlayback = vi.fn(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = fixture({ canDownload: false, beforePlayback });
    await wrapper.get('[data-native-recording-play]').trigger('click');
    await wrapper.get('[data-native-recording-play]').trigger('click');
    expect(beforePlayback).toHaveBeenCalledOnce();
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
    resolve(true);
    await flushPromises();
    expect(HTMLMediaElement.prototype.play).toHaveBeenCalledOnce();
    await wrapper.get('[data-native-recording-play]').trigger('click');
    expect(beforePlayback).toHaveBeenCalledOnce();
    expect(HTMLMediaElement.prototype.pause).toHaveBeenCalledOnce();
  });
  it('does not play when the current reproduction audit or authorization is rejected', async () => {
    const beforePlayback = vi.fn().mockResolvedValue(false);
    const wrapper = fixture({ canDownload: false, beforePlayback });
    await wrapper.get('[data-native-recording-play]').trigger('click');
    await flushPromises();
    expect(beforePlayback).toHaveBeenCalledOnce();
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
  });
  it('cannot play a removed selection after a delayed authorization response', async () => {
    let resolve;
    const beforePlayback = () =>
      new Promise(done => {
        resolve = done;
      });
    const wrapper = fixture({ canDownload: false, beforePlayback });
    await wrapper.get('[data-native-recording-play]').trigger('click');
    wrapper.unmount();
    resolve(true);
    await flushPromises();
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
  });

  it('keeps volume controls opt-in and changes only its existing audio element after an explicit input', async () => {
    const legacy = fixture();
    expect(legacy.find('[data-native-recording-volume]').exists()).toBe(false);
    const wrapper = fixture({
      canDownload: false,
      volumeLabel: 'SYNTHETIC volume',
    });
    await wrapper.get('[data-native-recording-volume]').setValue('0.35');
    expect(wrapper.get('audio').element.volume).toBeCloseTo(0.35);
    expect(legacy.get('audio').element.volume).toBe(1);
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
    expect(downloadFile).not.toHaveBeenCalled();
  });

  it('supports silence and full volume without authorizing playback or downloads', async () => {
    const authorize = vi.fn().mockResolvedValue(false);
    const wrapper = fixture({
      canDownload: false,
      beforePlayback: authorize,
      volumeLabel: 'SYNTHETIC volume',
    });
    await wrapper.get('[data-native-recording-volume]').setValue('0');
    expect(wrapper.get('audio').element.volume).toBe(0);
    await wrapper.get('[data-native-recording-volume]').setValue('1');
    expect(wrapper.get('audio').element.volume).toBe(1);
    await wrapper.get('[data-native-recording-play]').trigger('click');
    await flushPromises();
    expect(authorize).toHaveBeenCalledOnce();
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
    expect(downloadFile).not.toHaveBeenCalled();
  });

  it('does not carry a previous recording volume or media reference into a newly selected player', async () => {
    const first = fixture({ volumeLabel: 'SYNTHETIC volume' });
    await first.get('[data-native-recording-volume]').setValue('0.2');
    first.unmount();
    const second = fixture({
      src: 'blob:synthetic-other-recording',
      volumeLabel: 'SYNTHETIC volume',
    });
    expect(second.get('audio').element.volume).toBe(1);
    expect(second.get('[data-native-recording-volume]').element.value).toBe(
      '1'
    );
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
  });
});

describe('native player position synchronization', () => {
  it('moves by fifteen seconds within actual media bounds without starting playback or authorizing a download', async () => {
    const authorize = vi.fn().mockResolvedValue(false);
    const wrapper = fixture({
      beforePlayback: authorize,
      canDownload: false,
      rewindLabel: 'Voltar 15 segundos',
      forwardLabel: 'Avançar 15 segundos',
    });
    const audio = wrapper.get('audio');
    Object.defineProperty(audio.element, 'duration', {
      value: 60,
      configurable: true,
    });
    await audio.trigger('loadedmetadata');
    audio.element.currentTime = 20;
    await wrapper.get('[data-native-recording-forward]').trigger('click');
    expect(audio.element.currentTime).toBe(35);
    await wrapper.get('[data-native-recording-rewind]').trigger('click');
    expect(audio.element.currentTime).toBe(20);
    audio.element.currentTime = 5;
    await wrapper.get('[data-native-recording-rewind]').trigger('click');
    expect(audio.element.currentTime).toBe(0);
    audio.element.currentTime = 58;
    await wrapper.get('[data-native-recording-forward]').trigger('click');
    expect(audio.element.currentTime).toBe(60);
    expect(
      wrapper.emitted('positionChange').map(row => row[0].seconds)
    ).toEqual([35, 20, 0, 60]);
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
    expect(downloadFile).not.toHaveBeenCalled();
    expect(authorize).not.toHaveBeenCalled();
    await wrapper.get('[data-native-recording-play]').trigger('click');
    await flushPromises();
    expect(authorize).toHaveBeenCalledOnce();
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
  });

  it('requires real metadata and forgets skip readiness when the selected media changes', async () => {
    const wrapper = fixture({
      fallbackDuration: 90,
      rewindLabel: 'Voltar 15 segundos',
      forwardLabel: 'Avançar 15 segundos',
    });
    const audio = wrapper.get('audio');
    const forward = wrapper.get('[data-native-recording-forward]');
    expect(forward.element.disabled).toBe(true);
    await forward.trigger('click');
    expect(audio.element.currentTime).toBe(0);
    Object.defineProperty(audio.element, 'duration', {
      value: 60,
      configurable: true,
    });
    await audio.trigger('loadedmetadata');
    expect(forward.element.disabled).toBe(false);
    await wrapper.setProps({ src: 'blob:synthetic-other-recording' });
    expect(forward.element.disabled).toBe(true);
    await forward.trigger('click');
    expect(audio.element.currentTime).toBe(0);
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
  });

  it('seeks a loaded recording without starting sound and still authorizes its next playback', async () => {
    const authorize = vi.fn().mockResolvedValue(false);
    const wrapper = fixture({ beforePlayback: authorize, canDownload: false });
    const audio = wrapper.get('audio');
    Object.defineProperty(audio.element, 'duration', {
      value: 60,
      configurable: true,
    });
    await audio.trigger('loadedmetadata');
    await wrapper.setProps({
      seekRequest: { src: 'blob:synthetic-recording', seconds: 12.5 },
    });
    expect(audio.element.currentTime).toBe(12.5);
    expect(wrapper.emitted('positionChange').at(-1)).toEqual([
      { src: 'blob:synthetic-recording', seconds: 12.5 },
    ]);
    expect(authorize).not.toHaveBeenCalled();
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
    await wrapper.get('[data-native-recording-play]').trigger('click');
    await flushPromises();
    expect(authorize).toHaveBeenCalledOnce();
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
  });

  it('waits for real metadata before applying a pending transcript position', async () => {
    const wrapper = fixture({ fallbackDuration: 90 });
    const audio = wrapper.get('audio');
    await wrapper.setProps({
      seekRequest: { src: 'blob:synthetic-recording', seconds: 8 },
    });
    expect(audio.element.currentTime).toBe(0);
    Object.defineProperty(audio.element, 'duration', {
      value: 12,
      configurable: true,
    });
    await audio.trigger('loadedmetadata');
    expect(audio.element.currentTime).toBe(8);
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
  });

  it('discards pending timing after the source changes', async () => {
    const wrapper = fixture();
    const audio = wrapper.get('audio');
    await wrapper.setProps({
      seekRequest: { src: 'blob:synthetic-recording', seconds: 8 },
    });
    await wrapper.setProps({ src: 'blob:other' });
    Object.defineProperty(audio.element, 'duration', {
      value: 12,
      configurable: true,
    });
    await audio.trigger('loadedmetadata');
    expect(audio.element.currentTime).toBe(0);
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
  });

  it.each([-1, Number.NaN, Number.POSITIVE_INFINITY, 13, '8'])(
    'rejects an invalid or out-of-media position %s',
    async seconds => {
      const wrapper = fixture();
      const audio = wrapper.get('audio');
      Object.defineProperty(audio.element, 'duration', {
        value: 12,
        configurable: true,
      });
      await audio.trigger('loadedmetadata');
      await wrapper.setProps({
        seekRequest: { src: 'blob:synthetic-recording', seconds },
      });
      expect(audio.element.currentTime).toBe(0);
      expect(wrapper.emitted('positionChange')).toBeUndefined();
      expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled();
    }
  );

  it('ignores a seek request addressed to another source', async () => {
    const wrapper = fixture();
    const audio = wrapper.get('audio');
    Object.defineProperty(audio.element, 'duration', {
      value: 12,
      configurable: true,
    });
    await audio.trigger('loadedmetadata');
    await wrapper.setProps({ seekRequest: { src: 'blob:other', seconds: 8 } });
    expect(audio.element.currentTime).toBe(0);
  });

  it('reports actual playback and slider positions with source identity', async () => {
    const wrapper = fixture();
    const audio = wrapper.get('audio');
    Object.defineProperty(audio.element, 'duration', {
      value: 12,
      configurable: true,
    });
    await audio.trigger('loadedmetadata');
    audio.element.currentTime = 7;
    await audio.trigger('timeupdate');
    expect(wrapper.emitted('positionChange').at(-1)).toEqual([
      { src: 'blob:synthetic-recording', seconds: 7 },
    ]);
    await wrapper.get('[data-native-recording-seek]').setValue('4');
    expect(audio.element.currentTime).toBe(4);
    await audio.trigger('ended');
    expect(audio.element.currentTime).toBe(0);
    expect(wrapper.emitted('positionChange').at(-1)).toEqual([
      { src: 'blob:synthetic-recording', seconds: 0 },
    ]);
  });
});
