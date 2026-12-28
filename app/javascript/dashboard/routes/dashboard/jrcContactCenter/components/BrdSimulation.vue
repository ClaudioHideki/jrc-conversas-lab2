<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  menus: { type: Array, required: true },
  routing: { type: Array, required: true },
});
const { t } = useI18n();
const labels = computed(() => ({
  TITLE: t('JRC_CONTACT_CENTER.SIMULATION.TITLE'),
  HINT: t('JRC_CONTACT_CENTER.SIMULATION.HINT'),
  START: t('JRC_CONTACT_CENTER.SIMULATION.START'),
  END: t('JRC_CONTACT_CENTER.SIMULATION.END'),
  UNKNOWN: t('JRC_CONTACT_CENTER.SIMULATION.UNKNOWN'),
  CYCLE: t('JRC_CONTACT_CENTER.SIMULATION.CYCLE'),
  REPEAT: t('JRC_CONTACT_CENTER.SIMULATION.REPEAT'),
  BACK: t('JRC_CONTACT_CENTER.SIMULATION.BACK'),
  numbers: t('JRC_CONTACT_CENTER.SIMULATION.numbers'),
  ivr: t('JRC_CONTACT_CENTER.SIMULATION.ivr'),
  queues: t('JRC_CONTACT_CENTER.SIMULATION.queues'),
  extensions: t('JRC_CONTACT_CENTER.SIMULATION.extensions'),
  audio: t('JRC_CONTACT_CENTER.SIMULATION.audio'),
  end: t('JRC_CONTACT_CENTER.SIMULATION.end'),
}));
const label = key => labels.value[key];
const describe = node =>
  [node.key, label(node.resource), node.name].filter(Boolean).join(' · ');
const types = { Q: 'queues', R: 'extensions', U: 'ivr', A: 'audio' };
const path = ref([]);
const warning = ref('');
const roots = computed(() => [
  ...props.routing.filter(row => row.resource === 'numbers'),
  ...props.menus.map(row => ({ ...row, resource: 'ivr' })),
]);
const current = computed(() => path.value.at(-1));
function lookup(code, id) {
  if (!types[code] || !id) return null;
  const matches = (
    code === 'U'
      ? props.menus
      : props.routing.filter(row => row.resource === types[code])
  ).filter(row => String(row.id) === String(id));
  return matches.length === 1 ? { ...matches[0], resource: types[code] } : null;
}
function target(option) {
  if (option.unconfirmed) return null;
  if (option.redirect === 'F' && !option.id)
    return { name: label('END'), resource: 'end' };
  return lookup(option.redirect, option.id);
}
function follow(option) {
  const node = target(option);
  if (!node) {
    warning.value = label('UNKNOWN');
    return;
  }
  if (
    node.resource === 'ivr' &&
    path.value.some(item => item.resource === 'ivr' && item.id === node.id)
  ) {
    warning.value = label('CYCLE');
    return;
  }
  warning.value = '';
  path.value.push({ ...node, key: option.key });
}
const menuSummary = computed(() => {
  const menu = current.value;
  if (menu?.resource !== 'ivr') return '';
  return [
    label('audio'),
    lookup('A', menu.audio_id)?.name || label('UNKNOWN'),
    [menu.timeout ?? '—', t('JRC_CONTACT_CENTER.BRD_LIVE.SECONDS')].join(' '),
    [label('REPEAT'), menu.repeat ?? '—'].join(' '),
  ].join(' · ');
});
const selection = ref('');
watch(roots, () => {
  selection.value = '';
  path.value = [];
  warning.value = '';
});
function backTo(index) {
  path.value = path.value.slice(0, index + 1);
  warning.value = '';
}
function start(index) {
  warning.value = '';
  const root = roots.value[index];
  path.value = root ? [root] : [];
  if (root?.resource === 'numbers')
    follow({ redirect: root.redirect, id: root.target });
}
</script>

<template>
  <section
    class="my-3 rounded-xl border border-blue-200 bg-n-solid-1 p-4"
    data-brd-simulation
  >
    <h3 class="font-semibold text-n-brand">{{ label('TITLE') }}</h3>
    <p class="mb-3 text-sm text-n-slate-11">{{ label('HINT') }}</p>
    <select
      v-model="selection"
      :aria-label="label('START')"
      class="m-0 max-w-full"
      @change="start($event.target.value)"
    >
      <option value="">{{ label('START') }}</option>
      <option v-for="(root, index) in roots" :key="index" :value="index">
        {{ describe(root) + ' #' + root.id }}
      </option>
    </select>
    <ol class="my-3 flex list-none flex-wrap items-center gap-2 p-0">
      <li
        v-for="(node, index) in path"
        :key="index"
        class="rounded-lg bg-blue-50 p-2 text-sm text-blue-900"
      >
        <button
          v-if="index < path.length - 1"
          type="button"
          class="font-semibold underline underline-offset-2"
          @click="backTo(index)"
        >
          {{ describe(node) }}
        </button>
        <strong v-else aria-current="step">{{ describe(node) }}</strong>
      </li>
    </ol>
    <template v-if="current?.resource === 'ivr'">
      <p class="text-sm">{{ menuSummary }}</p>
      <div
        class="mt-3 grid gap-2 border-t border-blue-200 pt-3 sm:grid-cols-2 lg:grid-cols-3"
      >
        <button
          v-for="option in current.options"
          :key="option.key"
          :data-sim-key="option.key"
          type="button"
          class="relative rounded-lg border p-3 text-left hover:bg-n-brand/10"
          :class="
            target(option)
              ? 'border-n-weak'
              : 'border-amber-400 bg-amber-50 text-amber-950'
          "
          @click="follow(option)"
        >
          <strong class="mr-2 rounded bg-blue-700 px-2 py-1 text-white">{{
            option.key
          }}</strong>
          {{
            target(option)
              ? label(target(option).resource) + ' · ' + target(option).name
              : label('UNKNOWN')
          }}
        </button>
      </div>
      <p v-if="!current.options?.length">{{ label('UNKNOWN') }}</p>
    </template>
    <p
      v-if="warning"
      role="alert"
      class="mt-2 rounded bg-amber-50 p-2 text-amber-900"
    >
      {{ warning }}
    </p>
    <button
      v-if="path.length > 1"
      type="button"
      class="mt-3 text-n-brand"
      @click="backTo(path.length - 2)"
    >
      {{ label('BACK') }}
    </button>
  </section>
</template>
