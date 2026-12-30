<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  actions: { type: Array, required: true },
  receipts: { type: Array, required: true },
});
const emit = defineEmits(['select']);
const { tm, rt } = useI18n();
const label = key => rt(tm('JRC_CONTACT_CENTER.OPERATOR_DESK')[key]);
const query = ref('');
const filter = ref('');
const group = ref('');
const types = [
  ['BUSINESS', 'i-lucide-users', ['Clientes', 'Subusuários']],
  [
    'PHONE',
    'i-lucide-phone',
    [
      'DIDs administrativos',
      'Troncos administrativos',
      'Manutenção de ramais',
      'Contextos',
    ],
  ],
  [
    'SECURITY',
    'i-lucide-shield-check',
    [
      'Administradores',
      'Cargos',
      'Segundo fator',
      'Permissões',
      'Grupos de permissões',
      'Firewall',
      'IPs permitidos',
    ],
  ],
  [
    'INTEGRATIONS',
    'i-lucide-plug',
    [
      'Configuração de SMS',
      'SMS administrativo',
      'Pipedrive administrativo',
      'SipTek',
      'Síntese de voz administrativa',
      'Correio',
    ],
  ],
  ['AUDIT', 'i-lucide-history', ['Auditoria da central']],
  ['PLATFORM', 'i-lucide-settings', []],
];
const scopes = computed(() =>
  types
    .map(([key, icon, areas]) => ({
      key,
      icon,
      items: props.actions.filter(row =>
        key === 'PLATFORM'
          ? !types.some(([, , list]) => list.includes(row.area))
          : areas.includes(row.area)
      ),
    }))
    .filter(entry => entry.items.length)
);
const active = computed(() =>
  scopes.value.find(entry => entry.key === group.value)
);
const create = computed(() => props.actions.find(item => item.id === 'A055'));
const normalize = value =>
  value
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLocaleLowerCase();
const visible = computed(() => {
  const term = normalize(query.value.trim());
  const items = (active.value?.items || props.actions).filter(
    item =>
      (!filter.value || item.mode === filter.value) &&
      normalize([item.area, item.title, item.id].join(' ')).includes(term)
  );
  const areas = [...new Set(items.map(item => item.area))].sort((a, b) =>
    a.localeCompare(b, 'pt-BR')
  );
  return areas.map(area => ({
    area,
    items: items.filter(item => item.area === area),
  }));
});
const recent = computed(() =>
  props.receipts
    .map(receipt => ({
      ...receipt,
      item: props.actions.find(item => item.id === receipt.operation),
    }))
    .filter(entry => entry.item)
    .slice(0, 3)
);
function choose(key = '') {
  group.value = key;
  filter.value = '';
  query.value = '';
}
</script>

<template>
  <div data-operator-actions>
    <div class="mb-4 flex flex-wrap items-center justify-between gap-3">
      <div>
        <h2
          class="m-0 flex items-center gap-2 text-lg font-bold text-n-slate-12"
        >
          {{ label('VOLUME') }}
          <span class="rounded-lg bg-n-blue-2 px-2 text-sm text-n-blue-11">{{
            actions.length
          }}</span>
        </h2>
        <p class="mb-0 mt-1 text-xs text-n-slate-11">{{ label('BROWSE') }}</p>
      </div>
      <button
        v-if="create"
        type="button"
        data-create-did
        class="inline-flex items-center gap-2 rounded-lg bg-blue-700 px-4 py-2.5 font-semibold text-white hover:bg-blue-800"
        @click="emit('select', create)"
      >
        <span class="i-lucide-plus size-4" />{{ label('DID') }}
      </button>
    </div>
    <p
      v-if="!create && actions.some(item => item.id === 'A054')"
      class="mb-4 rounded-lg bg-n-blue-2 p-3 text-sm text-n-blue-11"
    >
      {{ label('PREREQ') }}
    </p>
    <nav
      class="mb-4 grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-6"
      :aria-label="label('LIST')"
    >
      <button
        v-for="entry in scopes"
        :key="entry.key"
        type="button"
        :aria-pressed="entry.key === group"
        class="flex flex-col items-start gap-2 rounded-xl border p-3 text-left font-semibold transition"
        :class="
          entry.key === group
            ? 'border-blue-700 bg-blue-700 text-white'
            : 'border-n-weak bg-n-solid-2 text-n-slate-12 hover:border-blue-500'
        "
        @click="choose(entry.key === group ? '' : entry.key)"
      >
        <span class="flex w-full items-center justify-between">
          <span
            :class="[
              entry.icon,
              entry.key === group ? 'text-white' : 'text-n-blue-11',
            ]"
            class="size-5"
          />
          <span class="text-xs">{{ entry.items.length }}</span>
        </span>
        {{ label(entry.key) }}
      </button>
    </nav>
    <div class="mb-3 flex flex-wrap items-center justify-between gap-2">
      <input
        v-model="query"
        type="search"
        :aria-label="label('SEARCH')"
        :placeholder="label('SEARCH')"
        class="mb-0 w-full min-w-0 rounded-lg border border-n-weak bg-n-solid-2 text-sm sm:max-w-sm"
      />
      <div class="inline-flex rounded-lg bg-n-alpha-1 p-1">
        <button
          v-for="mode in ['', 'read', 'write']"
          :key="mode"
          type="button"
          :aria-pressed="filter === mode"
          class="rounded-md px-3 py-1.5 font-medium"
          :class="
            filter === mode
              ? 'bg-n-solid-2 text-n-blue-11 shadow-sm'
              : 'text-n-slate-11'
          "
          @click="filter = mode"
        >
          {{ label(mode.toUpperCase() || 'ALL') }}
        </button>
      </div>
    </div>
    <p
      v-if="!visible.length"
      class="py-6 text-center text-n-slate-11"
      role="status"
    >
      {{ label('EMPTY') }}
    </p>
    <div class="grid items-start gap-3 md:grid-cols-2 xl:grid-cols-3">
      <section
        v-for="item in visible"
        :key="item.area"
        class="overflow-hidden rounded-xl border border-n-weak"
      >
        <h3
          class="m-0 bg-n-slate-2 px-3 py-2.5 text-sm font-bold text-n-slate-12"
        >
          {{ item.area }}
        </h3>
        <button
          v-for="action in item.items"
          :key="action.id"
          :data-operator-action="action.id"
          type="button"
          class="flex w-full items-center gap-2 border-t border-n-weak px-3 py-2.5 text-left text-n-slate-12 hover:bg-n-blue-2"
          @click="emit('select', action)"
        >
          <span
            :class="
              action.mode === 'read'
                ? 'i-lucide-search text-n-blue-11'
                : 'i-lucide-pencil text-n-amber-11'
            "
            class="size-4 shrink-0"
            :title="label(action.mode === 'read' ? 'SHOW' : 'CHANGE')"
          />
          <span class="flex-1">{{ action.title }}</span>
          <span class="text-xs text-n-slate-11">{{ action.id }}</span>
          <span
            class="i-lucide-chevron-right size-4 shrink-0 text-n-slate-10"
          />
        </button>
      </section>
    </div>
    <section v-if="recent.length" class="mt-4 border-t border-n-weak pt-4">
      <h3 class="mb-2 text-sm font-bold">{{ label('RECENT') }}</h3>
      <button
        v-for="row in recent"
        :key="row.id"
        type="button"
        class="me-4 mb-1 text-left text-xs text-n-blue-11 hover:underline"
        @click="emit('select', row.item)"
      >
        {{
          [
            '#' + row.id,
            row.item.title,
            rt(tm('JRC_CONTACT_CENTER.BRD_SUITE')[row.state.toUpperCase()]),
          ].join(' · ')
        }}
      </button>
    </section>
  </div>
</template>
