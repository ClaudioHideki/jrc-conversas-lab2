<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Icon from 'dashboard/components-next/icon/Icon.vue';

const props = defineProps({
  access: { type: Object, required: true },
  denied: { type: Array, required: true },
  projectsEnabled: { type: Boolean, required: true },
  readOnly: { type: Boolean, required: true },
  category: { type: String, required: true },
});
const emit = defineEmits(['change', 'projects', 'category']);
const { t } = useI18n();
const text = key => t(`JRC_CONTACT_CENTER.MODULE_MATRIX.${key}`);
const categories = ['modules', 'special', 'pabx', 'additional'];
const operations = [
  'view',
  'create',
  'edit',
  'delete',
  'export',
  'approve',
  'publish',
];
const query = ref('');
const normalize = value =>
  value
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .trim()
    .toLowerCase();
const rows = computed(() =>
  Object.entries(props.access.catalog).filter(([key]) =>
    normalize(text('MODULES.' + key)).includes(normalize(query.value))
  )
);
const isDenied = (key, action) => props.denied.includes(key + '.' + action);
const locked = (key, action) =>
  props.readOnly ||
  !props.access.editable ||
  (action !== 'view' && isDenied(key, 'view'));
const update = (key, action, enabled) => {
  if (locked(key, action) || !props.access.catalog[key]?.includes(action))
    return;
  const blocked = new Set(props.denied);
  const value = key + '.' + action;
  if (enabled) blocked.delete(value);
  else blocked.add(value);
  emit('change', Array.from(blocked).sort());
};
</script>

<template>
  <section class="min-w-0 space-y-3" data-agent-module-matrix>
    <div
      v-if="access.scope"
      class="grid grid-cols-1 gap-2 rounded-xl border border-n-weak bg-n-solid-1 p-3 text-sm sm:grid-cols-2"
    >
      <div v-for="(values, key) in access.scope" :key="key" class="min-w-0">
        <span class="text-xs font-semibold text-n-slate-11">{{
          text('SCOPE.' + key)
        }}</span>
        <p class="m-0 break-words">
          {{ values.join(' · ') || text('NO_LINKS') }}
        </p>
      </div>
    </div>
    <nav
      :aria-label="text('TITLE')"
      class="grid grid-cols-2 gap-1 rounded-xl bg-n-alpha-2 p-1 md:grid-cols-4"
    >
      <button
        v-for="tab in categories"
        :key="tab"
        type="button"
        class="flex min-h-10 items-center justify-center gap-2 rounded-lg px-2 py-2 text-sm font-medium"
        :class="
          tab === category
            ? 'bg-n-brand text-white'
            : 'text-n-blue-11 hover:bg-n-blue-3'
        "
        :aria-pressed="tab === category"
        :data-matrix-tab="tab"
        @click="emit('category', tab)"
      >
        <Icon
          :icon="
            {
              modules: 'i-lucide-grid-2x2',
              special: 'i-lucide-lock-keyhole',
              pabx: 'i-lucide-phone',
              additional: 'i-lucide-settings',
            }[tab]
          "
          class="size-4 shrink-0"
        />
        {{ text('TABS.' + tab) }}
      </button>
    </nav>
    <div v-show="category === 'modules'" class="space-y-3">
      <p class="m-0 rounded-lg bg-n-blue-2 p-3 text-sm text-n-blue-12">
        {{ text('HELP') }}
      </p>
      <label class="block text-sm font-medium">
        {{ text('SEARCH') }}
        <input
          v-model="query"
          type="search"
          maxlength="100"
          :placeholder="text('PLACEHOLDER')"
          class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
        />
      </label>
      <div
        tabindex="0"
        role="region"
        :aria-label="text('TITLE')"
        class="max-h-96 min-w-0 overflow-auto rounded-xl border border-n-weak"
      >
        <table class="w-full min-w-[46rem] border-collapse text-sm">
          <caption class="sr-only">
            {{
              text('TITLE')
            }}
          </caption>
          <thead class="sticky top-0 z-20 bg-n-blue-2 text-n-slate-12">
            <tr>
              <th class="sticky left-0 bg-n-blue-2 p-3 text-left" scope="col">
                {{ text('MODULE') }}
              </th>
              <th
                v-for="action in operations"
                :key="action"
                scope="col"
                class="p-2 text-center text-xs font-semibold"
              >
                {{ text('ACTIONS.' + action) }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="[key, actions] in rows"
              :key="key"
              class="border-t border-n-weak hover:bg-n-blue-2"
            >
              <th
                scope="row"
                class="sticky left-0 z-10 bg-n-solid-2 p-3 text-left font-medium"
              >
                {{ text('MODULES.' + key) }}
              </th>
              <td
                v-for="action in operations"
                :key="action"
                class="p-2 text-center"
              >
                <input
                  v-if="actions.includes(action)"
                  type="checkbox"
                  :aria-label="
                    text('MODULES.' + key) + ' · ' + text('ACTIONS.' + action)
                  "
                  :checked="!isDenied(key, 'view') && !isDenied(key, action)"
                  :disabled="locked(key, action)"
                  :data-module-operation="key + '.' + action"
                  class="size-4 cursor-pointer disabled:cursor-default disabled:opacity-50"
                  @change="update(key, action, $event.target.checked)"
                />
                <span
                  v-else
                  class="text-n-slate-9"
                  :title="text('NA')"
                  :aria-label="text('NA')"
                >
                  <span aria-hidden="true">&mdash;</span>
                  <span class="sr-only">{{ text('NA') }}</span>
                </span>
              </td>
            </tr>
          </tbody>
        </table>
        <p v-if="!rows.length" class="p-4 text-center text-sm">
          {{ text('EMPTY') }}
        </p>
      </div>
      <label
        v-if="access.projects_available"
        class="flex gap-2 rounded-lg bg-n-alpha-2 p-3 text-sm"
      >
        <input
          type="checkbox"
          data-projects-enabled
          :checked="projectsEnabled"
          :disabled="readOnly || !access.editable"
          @change="emit('projects', $event.target.checked)"
        />
        {{ text('PROJECTS_ENABLED') }}
      </label>
    </div>
  </section>
</template>
