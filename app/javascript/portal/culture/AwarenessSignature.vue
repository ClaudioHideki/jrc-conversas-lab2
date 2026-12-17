<script setup>
import { computed, ref } from 'vue';
import { request } from './client';
import { useCultureTranslations } from './translations';

const props = defineProps({
  base: { type: String, required: true },
  evidenceMode: { type: String, default: 'signature' },
  busy: Boolean,
  error: { type: String, default: '' },
});

const emit = defineEmits(['sign']);
const { t } = useCultureTranslations();
const dialog = ref(null);
const method = ref('profile');
const photo = ref(null);
const photoRequired = computed(() =>
  ['photo', 'both'].includes(props.evidenceMode)
);
function choosePhoto(event) {
  const file = event.target.files[0];
  photo.value = file?.size <= 5 * 1024 * 1024 ? file : null;
  if (!photo.value) event.target.value = '';
}
const strokes = ref([]);
const activePointer = ref(null);
const saveSignature = ref(false);
const saved = ref(null);
const loadingSaved = ref(false);
const savedError = ref(false);

async function manageSaved(methodName = 'GET') {
  if (loadingSaved.value) return;
  loadingSaved.value = true;
  savedError.value = false;
  saved.value = null;
  try {
    const result = await request(`${props.base}/signature`, {
      method: methodName,
    });
    saved.value = result.strokes || null;
  } catch {
    savedError.value = true;
  } finally {
    loadingSaved.value = false;
  }
}
const totalPoints = computed(() =>
  strokes.value.reduce((total, stroke) => total + stroke.length, 0)
);
const ready = computed(
  () =>
    (!photoRequired.value || !!photo.value) &&
    (method.value === 'photo' ||
      method.value === 'profile' ||
      (method.value === 'saved' && !!saved.value && !loadingSaved.value) ||
      (method.value === 'drawn' &&
        strokes.value.some(stroke => stroke.length > 1)))
);

function clear() {
  activePointer.value = null;
  strokes.value = [];
}

function open() {
  const photoInput = dialog.value.querySelector('input[type=file]');
  if (photoInput) photoInput.value = '';
  photo.value = null;
  method.value =
    { photo: 'photo', both: 'drawn' }[props.evidenceMode] || 'profile';
  saveSignature.value = false;
  saved.value = null;
  savedError.value = false;
  clear();
  dialog.value.showModal();
}

function close() {
  dialog.value.close();
}

defineExpose({ open, close });

function point(event) {
  const bounds = event.currentTarget.getBoundingClientRect();
  const normalize = (value, origin, size) =>
    Math.round(Math.min(1, Math.max(0, (value - origin) / size)) * 1000);
  return [
    normalize(event.clientX, bounds.left, bounds.width),
    normalize(event.clientY, bounds.top, bounds.height),
  ];
}

function start(event) {
  if (
    event.button !== 0 ||
    activePointer.value !== null ||
    strokes.value.length >= 80 ||
    totalPoints.value >= 1499
  )
    return;
  event.currentTarget.setPointerCapture(event.pointerId);
  activePointer.value = event.pointerId;
  strokes.value.push([point(event)]);
}

function move(event) {
  if (activePointer.value !== event.pointerId || totalPoints.value >= 1500)
    return;
  const stroke = strokes.value.at(-1);
  const next = point(event);
  const last = stroke.at(-1);
  if (last[0] !== next[0] || last[1] !== next[1]) stroke.push(next);
}

function finish(event) {
  if (activePointer.value !== event.pointerId) return;
  if (strokes.value.at(-1).length === 1) strokes.value.pop();
  activePointer.value = null;
}

function submit() {
  if (!ready.value) return;
  const completed = strokes.value.filter(stroke => stroke.length > 1);
  const drawn = method.value === 'drawn';
  emit(
    'sign',
    method.value,
    drawn ? completed : undefined,
    drawn && saveSignature.value,
    photo.value
  );
}
</script>

<template>
  <dialog
    ref="dialog"
    aria-labelledby="culture-signature-title"
    class="m-auto w-[min(34rem,calc(100%_-_2rem))] rounded-xl border border-n-weak bg-n-solid-1 p-5 text-n-slate-12 shadow-xl backdrop:bg-black/50"
  >
    <form class="grid gap-4" @submit.prevent="submit">
      <header>
        <h2 id="culture-signature-title" class="text-lg font-semibold">
          {{ t('signature_title') }}
        </h2>
        <p class="text-sm text-n-slate-11">{{ t('signature_hint') }}</p>
      </header>
      <label v-if="photoRequired" class="grid gap-1 text-sm">
        {{ t('evidence_photo') }}
        <input
          type="file"
          accept="image/jpeg,image/png"
          :disabled="busy"
          @change="choosePhoto"
        />
        <span class="text-n-slate-11">{{
          photo?.name || t('evidence_photo_help')
        }}</span>
      </label>
      <fieldset
        v-if="evidenceMode !== 'photo'"
        class="flex flex-wrap gap-4"
        :disabled="busy"
      >
        <legend class="sr-only">{{ t('signature_method') }}</legend>
        <label v-if="evidenceMode !== 'both'" class="flex items-center gap-2">
          <input v-model="method" type="radio" value="profile" />
          {{ t('signature_profile') }}
        </label>
        <label class="flex items-center gap-2">
          <input v-model="method" type="radio" value="drawn" />
          {{ t('signature_drawn') }}
        </label>
        <label class="flex items-center gap-2">
          <input
            v-model="method"
            type="radio"
            value="saved"
            @change="manageSaved()"
          />
          {{ t('signature_use_saved') }}
        </label>
      </fieldset>
      <div v-if="method === 'saved'" class="grid gap-2">
        <svg
          v-if="saved"
          class="h-36 w-full rounded-lg border border-n-blue-7 bg-n-blue-2 text-n-blue-11"
          viewBox="0 0 1000 1000"
          preserveAspectRatio="none"
          role="img"
          :aria-label="t('signature_use_saved')"
        >
          <polyline
            v-for="(stroke, index) in saved"
            :key="index"
            :points="stroke.map(point => point.join(',')).join(' ')"
            fill="none"
            stroke="currentColor"
            stroke-width="2"
            vector-effect="non-scaling-stroke"
          />
        </svg>
        <button
          v-if="saved"
          type="button"
          class="justify-self-start text-sm text-n-blue-11 underline"
          :disabled="busy"
          @click="manageSaved('DELETE')"
        >
          {{ t('signature_remove_saved') }}
        </button>
        <p v-else role="status" class="text-sm text-n-slate-11">
          {{
            t(
              loadingSaved
                ? 'busy'
                : savedError
                  ? 'error'
                  : 'signature_no_saved'
            )
          }}
        </p>
      </div>
      <div v-if="method === 'drawn'" class="grid gap-2">
        <p class="text-sm text-n-slate-11">{{ t('signature_draw_hint') }}</p>
        <svg
          class="h-36 w-full touch-none rounded-lg border border-dashed border-n-blue-7 bg-n-blue-2 text-n-blue-11"
          viewBox="0 0 1000 1000"
          preserveAspectRatio="none"
          role="img"
          :aria-label="t('signature_draw_hint')"
          @pointerdown="start"
          @pointermove="move"
          @pointerup="finish"
          @pointercancel="finish"
          @lostpointercapture="finish"
        >
          <polyline
            v-for="(stroke, index) in strokes"
            :key="index"
            :points="stroke.map(point => point.join(',')).join(' ')"
            fill="none"
            stroke="currentColor"
            stroke-width="2"
            stroke-linecap="round"
            stroke-linejoin="round"
            vector-effect="non-scaling-stroke"
          />
        </svg>
        <button
          type="button"
          class="justify-self-start text-sm text-n-blue-11"
          :disabled="busy"
          @click="clear"
        >
          {{ t('signature_clear') }}
        </button>
        <label class="flex items-center gap-2 text-sm">
          <input v-model="saveSignature" type="checkbox" :disabled="busy" />
          {{ t('signature_save') }}
        </label>
      </div>
      <p v-if="error" role="alert" class="text-sm text-n-ruby-11">
        {{ t(error) }}
      </p>
      <footer class="flex justify-end gap-2">
        <button
          type="button"
          class="rounded-lg border border-n-weak px-3 py-2"
          :disabled="busy"
          @click="close"
        >
          {{ t('cancel') }}
        </button>
        <button
          type="submit"
          :disabled="!ready || busy"
          class="rounded-lg bg-n-blue-9 px-3 py-2 font-semibold text-white disabled:opacity-50"
        >
          {{ t('signature_submit') }}
        </button>
      </footer>
    </form>
  </dialog>
</template>
