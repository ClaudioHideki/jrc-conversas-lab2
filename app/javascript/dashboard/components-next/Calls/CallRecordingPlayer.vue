<script setup>
import {
  computed,
  getCurrentInstance,
  onBeforeUnmount,
  ref,
  useTemplateRef,
  watch,
} from 'vue';
import { downloadFile } from '@chatwoot/utils';
import { useEmitter } from 'dashboard/composables/emitter';
import { emitter } from 'shared/helpers/mitt';
import Button from 'dashboard/components-next/button/Button.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';

const props = defineProps({
  src: {
    type: String,
    required: true,
  },
  canDownload: {
    type: Boolean,
    default: true,
  },
  beforePlayback: { type: Function, default: null },
  seekRequest: { type: Object, default: null },
  volumeLabel: { type: String, default: '' },
  rewindLabel: { type: String, default: '' },
  forwardLabel: { type: String, default: '' },
  fallbackDuration: {
    type: Number,
    default: 0,
  },
});

const emit = defineEmits(['error', 'positionChange']);
const PLAYBACK_SPEEDS = [1, 1.5, 2];
const SKIP_SECONDS = 15;

const audioPlayer = useTemplateRef('audioPlayer');
const { uid } = getCurrentInstance();

const isPlaying = ref(false);
const playbackPending = ref(false);
const currentTime = ref(0);
const duration = ref(props.fallbackDuration);
const playbackSpeed = ref(1);
const volume = ref(1);
const metadataSource = ref('');
const canSkip = computed(() => metadataSource.value === props.src);
let pendingSeek = null;

const reportPosition = seconds => {
  currentTime.value = seconds;
  emit('positionChange', { src: props.src, seconds });
};
const seekTo = seconds => {
  const player = audioPlayer.value;
  if (
    !player ||
    !Number.isFinite(player.duration) ||
    player.duration <= 0 ||
    !Number.isFinite(seconds) ||
    seconds < 0 ||
    seconds > player.duration
  )
    return false;
  player.currentTime = seconds;
  reportPosition(seconds);
  return true;
};

const onLoadedMetadata = () => {
  const loadedDuration = audioPlayer.value?.duration;
  metadataSource.value =
    Number.isFinite(loadedDuration) && loadedDuration > 0 ? props.src : '';
  if (Number.isFinite(loadedDuration)) duration.value = loadedDuration;
  if (pendingSeek?.src === props.src) seekTo(pendingSeek.seconds);
  pendingSeek = null;
};

watch(
  () => props.src,
  () => {
    metadataSource.value = '';
    pendingSeek = null;
    audioPlayer.value?.pause();
    isPlaying.value = false;
    reportPosition(0);
  },
  { flush: 'sync' }
);
watch(
  () => props.seekRequest,
  request => {
    pendingSeek = null;
    if (
      !request ||
      request.src !== props.src ||
      !Number.isFinite(request.seconds) ||
      request.seconds < 0
    )
      return;
    // Positioning never starts playback or bypasses beforePlayback.
    if (
      !seekTo(request.seconds) &&
      !Number.isFinite(audioPlayer.value?.duration)
    )
      pendingSeek = { src: props.src, seconds: request.seconds };
  },
  { immediate: true, flush: 'post' }
);

const formatTime = time => {
  if (!time || Number.isNaN(time)) return '00:00';
  const minutes = Math.floor(time / 60);
  const seconds = Math.floor(time % 60);
  return `${minutes.toString().padStart(2, '0')}:${seconds.toString().padStart(2, '0')}`;
};

const playbackSpeedLabel = computed(() => `${playbackSpeed.value}x`);

const displayedTime = computed(() =>
  formatTime(
    isPlaying.value || currentTime.value ? currentTime.value : duration.value
  )
);

// Only one recording should play at a time across the list.
useEmitter('pause_playing_audio', currentPlayingId => {
  if (currentPlayingId !== uid && isPlaying.value) {
    audioPlayer.value?.pause();
    isPlaying.value = false;
  }
});

const playbackFailed = () => {
  isPlaying.value = false;
  emit('error');
};
onBeforeUnmount(() => audioPlayer.value?.pause());

const playOrPause = async () => {
  if (playbackPending.value) return;
  if (isPlaying.value) {
    audioPlayer.value.pause();
    isPlaying.value = false;
  } else {
    playbackPending.value = true;
    const player = audioPlayer.value;
    const source = props.src;
    try {
      if (props.beforePlayback && (await props.beforePlayback()) !== true)
        return;
      if (!player || player !== audioPlayer.value || source !== props.src)
        return;
      emitter.emit('pause_playing_audio', uid);
      await player.play();
      isPlaying.value = true;
    } catch {
      playbackFailed();
    } finally {
      playbackPending.value = false;
    }
  }
};

const onTimeUpdate = () => {
  const seconds = audioPlayer.value?.currentTime;
  if (Number.isFinite(seconds) && seconds >= 0) reportPosition(seconds);
};

const seek = event => {
  seekTo(Number(event.target.value));
};

const skip = seconds => {
  const player = audioPlayer.value;
  if (!canSkip.value || !Number.isFinite(player?.currentTime)) return;
  seekTo(Math.min(player.duration, Math.max(0, player.currentTime + seconds)));
};

const changeVolume = event => {
  const value = Number(event.target.value);
  if (!Number.isFinite(value) || value < 0 || value > 1 || !audioPlayer.value)
    return;
  audioPlayer.value.volume = value;
  volume.value = value;
};

const onEnd = () => {
  isPlaying.value = false;
  audioPlayer.value.currentTime = 0;
  reportPosition(0);
};

const changePlaybackSpeed = () => {
  const currentIndex = PLAYBACK_SPEEDS.indexOf(playbackSpeed.value);
  playbackSpeed.value =
    PLAYBACK_SPEEDS[(currentIndex + 1) % PLAYBACK_SPEEDS.length];
  audioPlayer.value.playbackRate = playbackSpeed.value;
};

const downloadRecording = () => {
  if (!props.canDownload) return;
  downloadFile({ url: props.src, type: 'audio' });
};
</script>

<template>
  <div
    class="flex items-center justify-center gap-2 px-2 bg-n-alpha-1 dark:bg-n-alpha-2 overflow-hidden"
    :class="
      volumeLabel ? 'h-auto flex-wrap rounded-xl py-2' : 'h-9 rounded-full'
    "
    @click.stop
  >
    <audio
      ref="audioPlayer"
      class="hidden"
      playsinline
      @loadedmetadata="onLoadedMetadata"
      @timeupdate="onTimeUpdate"
      @ended="onEnd"
      @error="playbackFailed"
    >
      <source :src="src" />
    </audio>
    <Button
      variant="ghost"
      color="slate"
      size="xs"
      class="!w-6 !p-0 text-n-slate-12"
      data-native-recording-play
      :disabled="playbackPending"
      @click="playOrPause"
    >
      <template #icon>
        <Icon
          :icon="isPlaying ? 'i-lucide-pause' : 'i-lucide-play'"
          class="size-4 flex-shrink-0"
        />
      </template>
    </Button>
    <Button
      v-if="rewindLabel"
      variant="ghost"
      color="slate"
      size="xs"
      :disabled="!canSkip"
      :aria-label="rewindLabel"
      :title="rewindLabel"
      class="!px-1 text-n-slate-12"
      data-native-recording-rewind
      @click="skip(-SKIP_SECONDS)"
    >
      <Icon icon="i-lucide-rotate-ccw" class="size-4 shrink-0" />
      <span class="text-xs tabular-nums">{{ SKIP_SECONDS }}</span>
    </Button>
    <Button
      v-if="forwardLabel"
      variant="ghost"
      color="slate"
      size="xs"
      :disabled="!canSkip"
      :aria-label="forwardLabel"
      :title="forwardLabel"
      class="!px-1 text-n-slate-12"
      data-native-recording-forward
      @click="skip(SKIP_SECONDS)"
    >
      <Icon icon="i-lucide-rotate-cw" class="size-4 shrink-0" />
      <span class="text-xs tabular-nums">{{ SKIP_SECONDS }}</span>
    </Button>
    <input
      type="range"
      min="0"
      :max="duration || 0"
      :value="currentTime"
      data-native-recording-seek
      class="flex-1 min-w-0 lg:grow-0 lg:basis-24 h-1 rounded-lg appearance-none cursor-pointer bg-n-slate-12/30 accent-n-slate-11"
      @input="seek"
    />
    <span class="text-sm tabular-nums text-n-slate-11 shrink-0">
      {{ displayedTime }}
    </span>
    <div class="w-px h-3.5 bg-n-slate-6 shrink-0" />
    <Button
      variant="ghost"
      color="slate"
      size="xs"
      :label="playbackSpeedLabel"
      class="!px-1 min-w-6 !text-n-slate-11"
      @click="changePlaybackSpeed"
    />
    <div class="w-px h-3.5 bg-n-slate-6 shrink-0" />
    <Button
      v-if="canDownload"
      data-native-recording-download
      variant="ghost"
      color="slate"
      size="xs"
      class="!w-6 !p-0 text-n-slate-11"
      @click="downloadRecording"
    >
      <template #icon>
        <Icon icon="i-lucide-download" class="size-4 flex-shrink-0" />
      </template>
    </Button>
    <label v-if="volumeLabel" class="flex basis-full items-center gap-2 px-2">
      <span class="text-xs text-n-slate-11">{{ volumeLabel }}</span>
      <input
        type="range"
        min="0"
        max="1"
        step="0.05"
        :value="volume"
        :aria-label="volumeLabel"
        :aria-valuetext="`${Math.round(volume * 100)}%`"
        class="min-w-0 flex-1 accent-n-slate-11"
        data-native-recording-volume
        @input="changeVolume"
      />
    </label>
  </div>
</template>
