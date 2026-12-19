<script setup>
import { useControlDeskView } from '../controlDeskView';
import { computed, getCurrentInstance, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import { useEmitter } from 'dashboard/composables/emitter';
import { emitter } from 'shared/helpers/mitt';
import { useAudioSynthesisDraft } from '../composables/useAudioSynthesisDraft';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  unitId: { type: String, required: true },
  contextKey: { type: String, required: true },
  maxBytes: { type: Number, required: true },
  disabled: { type: Boolean, default: false },
});
const emit = defineEmits(['selected', 'discard', 'busy', 'denied']);
const { rt, tm } = useI18n();
const { uid } = getCurrentInstance();
const ids = Object.fromEntries(
  ['text', 'voice', 'speed', 'instructions'].map(name => [
    name,
    'nico-audio-' + name + '-' + uid,
  ])
);
const label = (name, values = {}) =>
  rt(tm('JRC_CONTACT_CENTER_SYNTHESIS')[name], values);
const draft = useAudioSynthesisDraft({
  accountId: computed(() => props.accountId),
  unitId: computed(() => props.unitId),
  contextKey: computed(() => props.contextKey),
  maxBytes: computed(() => props.maxBytes),
  disabled: computed(() => props.disabled),
  onSelected: value => emit('selected', value),
  onDiscard: () => emit('discard'),
  onBusy: value => emit('busy', value),
  onDenied: () => emit('denied'),
});
const {
  configuration,
  receipt,
  text,
  voice,
  speed,
  instructions,
  state,
  error,
  busy,
  previewUrl,
  newAttemptReviewed,
  uncertain,
  canGenerate,
} = draft;
const player = ref(null);
useEmitter('pause_playing_audio', current => {
  if (current !== uid) player.value?.pause();
});
const startedPlaying = () => emitter.emit('pause_playing_audio', uid);
watch(previewUrl, () => player.value?.pause(), { flush: 'sync' });
const characterCount = computed(() => Array.from(text.value).length);
const tones = ['STANDARD', 'INSTITUTIONAL', 'FRIENDLY', 'FORMAL'];
const toneInstructions = tone =>
  tone === 'STANDARD' ? '' : label('TONE_' + tone + '_INSTRUCTIONS');
onMounted(draft.configure);
const inDesk = useControlDeskView();
</script>

<template>
  <section
    :class="
      inDesk &&
      'rounded-2xl border border-blue-200 bg-gradient-to-br from-white to-[#f1f6ff] p-4 shadow-[0_3px_8px_#174fc51f] dark:border-blue-800 dark:from-slate-900 dark:to-blue-950 [&_input:not([type=checkbox]):not([type=radio])]:rounded-lg [&_select]:rounded-lg [&_textarea]:rounded-lg [&_h4]:text-lg [&_h4]:font-bold'
    "
    data-audio-synthesis-draft
    class="min-w-0 space-y-4 rounded-xl border border-n-weak bg-n-solid-1 p-4 text-sm text-n-slate-12"
    :aria-label="label('TITLE')"
  >
    <div class="flex min-w-0 items-start gap-2">
      <Icon icon="i-lucide-sparkles" class="size-5 shrink-0 text-n-blue-11" />
      <div class="min-w-0">
        <h4 class="break-words font-semibold">{{ label('TITLE') }}</h4>
        <p class="break-words text-n-slate-11">{{ label('DESCRIPTION') }}</p>
      </div>
    </div>
    <p v-if="busy" role="status" class="break-words text-n-blue-11">
      {{ label(state === 'processing' ? 'GENERATING' : 'LOADING') }}
    </p>
    <p
      v-if="error"
      role="alert"
      data-audio-synthesis-error
      class="break-words text-n-ruby-11"
    >
      {{ label(error) }}
    </p>
    <button
      v-if="(!configuration || error === 'INPUT_REJECTED') && !busy"
      type="button"
      :disabled="disabled"
      data-reload-speech-configuration
      class="rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11 disabled:opacity-40"
      @click="draft.configure"
    >
      {{ label('RELOAD_CONFIGURATION') }}
    </button>
    <fieldset
      v-if="configuration"
      :disabled="disabled || busy"
      class="min-w-0 space-y-4 disabled:opacity-60"
    >
      <label :for="ids.text" class="block min-w-0">
        <span class="font-medium">{{ label('TEXT') }}</span>
        <textarea
          :id="ids.text"
          v-model="text"
          rows="6"
          :maxlength="configuration.maximum_characters"
          data-audio-synthesis-text
          class="mt-1 block w-full min-w-0 max-w-full resize-y rounded-lg border border-n-weak bg-n-solid-1 p-3 text-n-slate-12"
        />
        <span
          class="mt-1 block text-right text-xs text-n-slate-11"
          data-synthesis-character-count
          >{{
            label('CHARACTERS', {
              count: characterCount,
              maximum: configuration.maximum_characters,
            })
          }}
        </span>
      </label>
      <div class="grid min-w-0 gap-4 sm:grid-cols-2">
        <label :for="ids.voice" class="block min-w-0">
          <span>{{ label('VOICE') }}</span>
          <select
            :id="ids.voice"
            v-model="voice"
            data-audio-synthesis-voice
            class="mt-1 w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
          >
            <option value="">{{ label('SELECT_VOICE') }}</option>
            <option
              v-for="item in configuration.voices"
              :key="item"
              :value="item"
            >
              {{ item }}
            </option>
          </select>
        </label>
        <label :for="ids.speed" class="block min-w-0">
          <span>{{ label('SPEED') }}</span>
          <input
            :id="ids.speed"
            v-model.number="speed"
            type="number"
            :min="configuration.speed_minimum"
            :max="configuration.speed_maximum"
            step="0.05"
            data-audio-synthesis-speed
            class="mt-1 w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
          />
        </label>
      </div>
      <div
        v-if="configuration.instructions_supported"
        class="min-w-0 space-y-2"
      >
        <p>{{ label('TONE') }}</p>
        <div class="flex min-w-0 flex-wrap gap-2">
          <button
            v-for="tone in tones"
            :key="tone"
            type="button"
            :data-synthesis-tone="tone"
            :aria-pressed="instructions === toneInstructions(tone)"
            class="max-w-full break-words rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11"
            :class="
              instructions === toneInstructions(tone)
                ? 'bg-n-blue-3'
                : 'bg-n-solid-1'
            "
            @click="instructions = toneInstructions(tone)"
          >
            {{ label('TONE_' + tone) }}
          </button>
        </div>
        <label :for="ids.instructions" class="block min-w-0">
          <span>{{ label('INSTRUCTIONS') }}</span>
          <textarea
            :id="ids.instructions"
            v-model="instructions"
            :maxlength="configuration.maximum_characters"
            rows="2"
            data-audio-synthesis-instructions
            class="mt-1 w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-1 p-2"
          />
        </label>
      </div>
    </fieldset>
    <p
      v-if="configuration"
      class="break-words text-xs text-n-slate-11"
      data-audio-synthesis-provider
    >
      {{
        label('PROVIDER', {
          provider: receipt?.provider_id || configuration.provider_id,
          model: receipt?.model || configuration.model,
        })
      }}
    </p>
    <p
      v-if="state === 'processing'"
      role="status"
      class="break-words text-n-amber-11"
    >
      {{ label('PROCESSING') }}
    </p>
    <p v-if="uncertain" class="break-words text-n-amber-11">
      {{ label('UNCERTAIN') }}
    </p>
    <label
      v-if="state === 'uncertain'"
      class="flex min-w-0 items-start gap-2 rounded-lg border border-n-amber-6 p-3"
    >
      <input
        v-model="newAttemptReviewed"
        type="checkbox"
        :disabled="disabled || busy"
        data-review-new-speech-attempt
      />
      <span class="min-w-0 break-words">{{ label('NEW_ATTEMPT_REVIEW') }}</span>
    </label>
    <audio
      v-if="previewUrl"
      ref="player"
      :src="previewUrl"
      controls
      preload="metadata"
      :aria-label="label('PREVIEW')"
      data-audio-synthesis-preview
      class="block w-full min-w-0 max-w-full [color-scheme:light] dark:[color-scheme:dark]"
      @play="startedPlaying"
      @error="draft.previewFailed"
    />
    <p
      class="break-words rounded-lg border border-n-blue-6 bg-n-blue-2 p-3 text-n-blue-11"
    >
      {{ label('NO_PUBLISH') }}
    </p>
    <div class="flex min-w-0 flex-wrap gap-2">
      <button
        type="button"
        :disabled="!canGenerate"
        data-generate-institutional-speech
        class="max-w-full break-words rounded-lg bg-n-brand px-3 py-2 text-white disabled:opacity-40"
        @click="draft.generate"
      >
        {{ label(receipt ? 'GENERATE_VERSION' : 'GENERATE') }}
      </button>
      <button
        v-if="state !== 'idle'"
        type="button"
        :disabled="disabled || busy"
        data-recover-institutional-speech
        class="max-w-full break-words rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11 disabled:opacity-40"
        @click="draft.recover"
      >
        {{ label('RECOVER') }}
      </button>
      <button
        v-if="receipt"
        type="button"
        :disabled="disabled || busy"
        data-discard-institutional-speech
        class="max-w-full break-words rounded-lg border border-n-weak px-3 py-2 disabled:opacity-40"
        @click="draft.cancel"
      >
        {{ label('DISCARD') }}
      </button>
    </div>
  </section>
</template>
