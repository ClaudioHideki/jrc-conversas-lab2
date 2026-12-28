<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  menus: { type: Array, required: true },
  routing: { type: Array, required: true },
});
const { t } = useI18n();
const label = key => t('JRC_CONTACT_CENTER.SIMULATION.' + key);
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
      :aria-label="label('START')"
      class="m-0 max-w-full"
      @change="start($event.target.value)"
    >
      <option value="">{{ label('START') }}</option>
      <option v-for="(root, index) in roots" :key="index" :value="index">
        {{ label(root.resource) }} · {{ root.name }} #{{ root.id }}
      </option>
    </select>
    <ol class="my-3 flex flex-wrap items-center gap-2">
      <li
        v-for="(node, index) in path"
        :key="index"
        class="rounded-lg bg-blue-50 p-2 text-sm text-blue-900"
      >
        {{ index ? '→ ' : '' }}{{ node.key ? node.key + ' · ' : ''
        }}{{ label(node.resource) }} · {{ node.name }}
      </li>
    </ol>
    <template v-if="current?.resource === 'ivr'">
      <p class="text-sm">
        {{ label('audio') }} ·
        {{ lookup('A', current.audio_id)?.name || label('UNKNOWN') }} ·
        {{ current.timeout ?? '—' }}
        {{ t('JRC_CONTACT_CENTER.BRD_LIVE.SECONDS') }} · {{ label('REPEAT') }}
        {{ current.repeat ?? '—' }}
      </p>
      <div
        class="mt-3 grid gap-2 border-t border-blue-200 pt-3 sm:grid-cols-2 lg:grid-cols-3"
      >
        <button
          v-for="option in current.options"
          :key="option.key"
          type="button"
          class="rounded-lg border border-n-weak p-3 text-left hover:bg-n-brand/10"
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
      @click="
        path.pop();
        warning = '';
      "
    >
      {{ label('BACK') }}
    </button>
  </section>
</template>
