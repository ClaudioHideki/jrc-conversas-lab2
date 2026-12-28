<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import DeskMetrics from './DeskMetrics.vue';
const props = defineProps({
  summary: { type: Object, default: () => ({}) },
  tab: { type: String, required: true },
  rows: { type: Array, required: true },
  labels: { type: Map, required: true },
  editable: Boolean,
  busy: Boolean,
  failed: Boolean,
  query: { type: String, default: '' },
  status: { type: String, default: '' },
  meta: { type: Object, required: true },
  page: { type: Number, required: true },
});
defineEmits(['tab', 'search', 'page', 'create', 'edit', 'links']);
const { t } = useI18n();
const tr = (key, args = {}) => t('JRC_CONTACT_CENTER.STAFF.' + key, args);
const q = ref(props.query);
const filter = ref(props.status);
watch(
  () => props.query,
  v => {
    q.value = v;
  }
);
watch(
  () => props.status,
  v => {
    filter.value = v;
  }
);
const stats = computed(() => {
  const data = props.summary;
  return [
    [tr('queues'), data.total, 'i-lucide-layers', 'bg-blue-50 text-blue-700'],
    [tr('teams'), data.teams, 'i-lucide-users', 'bg-blue-50 text-blue-700'],
    [
      tr('ACTIVE_LINKS'),
      data.links,
      'i-lucide-link',
      'bg-blue-50 text-blue-700',
    ],
    [
      tr('PERCENT'),
      data.total ? Math.round((100 * data.active) / data.total) + '%' : '—',
      'i-lucide-circle-check',
      'bg-green-50 text-green-700',
    ],
  ];
});
const input =
  '!m-0 !h-10 !min-w-0 !rounded-lg !border !border-solid !border-blue-100 !bg-white !px-3 !text-sm !text-slate-900 dark:!border-slate-600 dark:!bg-slate-800 dark:!text-white';
const primary =
  'inline-flex min-h-10 items-center justify-center gap-2 rounded-lg bg-gradient-to-b from-blue-600 to-blue-800 px-4 text-sm font-semibold text-white shadow-md disabled:opacity-50';
</script>

<template>
  <section class="space-y-4 text-[#091d4c] dark:text-blue-50" data-queue-desk>
    <nav
      class="grid max-w-2xl grid-cols-3 gap-2"
      :aria-label="tr('QUEUE_TITLE')"
    >
      <button
        v-for="key in ['queues', 'teams', 'memberships']"
        :key="key"
        type="button"
        :aria-pressed="tab === key"
        class="flex min-h-11 items-center justify-center gap-2 rounded-lg border border-blue-100 text-sm font-semibold shadow-sm"
        :class="
          tab === key
            ? 'border-blue-700 bg-gradient-to-b from-blue-600 to-blue-800 text-white'
            : 'bg-white text-blue-800 hover:bg-blue-50 dark:bg-slate-800 dark:text-blue-100'
        "
        @click="$emit('tab', key)"
      >
        <span
          class="size-5"
          :class="
            {
              queues: 'i-lucide-layers',
              teams: 'i-lucide-users',
              memberships: 'i-lucide-link',
            }[key]
          "
        />{{ tr(key) }}
      </button>
    </nav>
    <DeskMetrics :items="stats" />
    <div
      v-if="tab === 'queues'"
      class="space-y-3 rounded-2xl border border-blue-100 bg-white p-4 text-sm shadow-md dark:border-slate-700 dark:bg-slate-900"
    >
      <form
        class="flex flex-wrap items-center gap-2"
        @submit.prevent="$emit('search', q, filter)"
      >
        <input
          type="search"
          v-model="q"
          :class="input"
          class="!w-auto flex-1"
          :aria-label="tr('FIND_QUEUE')"
          :placeholder="tr('FIND_QUEUE')"
        />
        <label class="min-w-36" data-resource-status-filter>
          <span class="sr-only">{{ tr('STATUS') }}</span
          ><select v-model="filter" :class="input">
            <option value="">{{ tr('ALL_STATUS') }}</option>
            <option value="active">{{ tr('ON') }}</option>
            <option value="inactive">{{ tr('OFF') }}</option>
          </select></label
        >
        <button
          type="submit"
          class="rounded-lg border border-blue-100 px-3 py-2 font-semibold text-blue-700 dark:text-blue-200"
        >
          {{ tr('APPLY') }}
        </button>
        <button
          type="button"
          class="p-2 text-blue-700 dark:text-blue-200"
          :aria-label="tr('CLEAR')"
          :title="tr('CLEAR')"
          @click="
            q = '';
            filter = '';
            $emit('search', '', '');
          "
        >
          <span class="i-lucide-filter-x size-4" />
        </button>
        <button
          v-if="editable"
          type="button"
          :class="primary"
          class="ml-auto"
          data-create
          :disabled="busy"
          @click="$emit('create')"
        >
          <span class="i-lucide-plus size-4" />{{ tr('NEW_QUEUE') }}
        </button>
      </form>
      <p v-if="busy" role="status">{{ tr('LOADING') }}</p>
      <p v-else-if="failed" role="alert">{{ tr('LOAD_ERROR') }}</p>
      <p v-else-if="!rows.length">{{ tr('NONE') }}</p>
      <div v-else class="max-w-full overflow-x-auto rounded-xl">
        <table class="w-full min-w-[740px] text-left text-sm">
          <thead
            class="bg-blue-50 text-blue-950 dark:bg-blue-950 dark:text-blue-100"
          >
            <tr>
              <th
                v-for="key in [
                  'QUEUE',
                  'DESC',
                  'STRATEGY',
                  'LINKED',
                  'STATUS',
                  'ACTIONS',
                ]"
                :key="key"
                class="p-3 text-xs"
              >
                {{ tr(key) }}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr
              v-for="row in rows"
              :key="row.id"
              class="border-b border-blue-100 hover:bg-blue-50/60 dark:border-slate-700 dark:hover:bg-slate-800"
              :data-queue-summary="
                row.strategy || row.status ? true : undefined
              "
              data-resource-row
              :data-resource-id="row.id"
            >
              <td class="p-3 font-semibold">
                <span
                  class="i-lucide-headphones mr-2 size-4 align-middle text-blue-700"
                />{{ row.name }}
              </td>
              <td class="p-3">
                {{
                  row.settings?.description ||
                  row.description ||
                  row.unit_name ||
                  '—'
                }}<small class="block text-slate-500"
                  >{{ row.code }} ·
                  {{
                    row.service_kind === 'voice'
                      ? t('JRC_CONTACT_CENTER.ADMIN.VOICE')
                      : row.service_kind
                  }}</small
                >
              </td>
              <td class="p-3">
                <span
                  class="inline-flex items-center gap-1 rounded-md bg-blue-50 px-2 py-1 text-xs font-semibold text-blue-800"
                  data-queue-strategy
                  ><span class="i-lucide-shuffle size-4" />{{
                    labels.get(row.strategy) || row.strategy || '—'
                  }}</span
                >
              </td>
              <td class="p-3">
                <span
                  v-if="summary.by_queue?.[row.id]?.length"
                  class="i-lucide-users mr-1 size-4 align-middle text-blue-700"
                />{{ summary.by_queue?.[row.id]?.join(', ') || '—' }}
              </td>
              <td class="p-3" data-queue-status>
                <span
                  v-if="row.status"
                  class="inline-flex items-center gap-1 rounded-full px-2 py-1 text-xs font-semibold"
                  :class="
                    row.status === 'active'
                      ? 'bg-green-50 text-green-800'
                      : 'bg-slate-100 text-slate-700'
                  "
                  ><span class="size-1.5 rounded-full bg-current" />{{
                    row.status === 'active'
                      ? t('JRC_CONTACT_CENTER.ADMIN.ACTIVE')
                      : row.status === 'inactive'
                        ? t('JRC_CONTACT_CENTER.ADMIN.INACTIVE')
                        : row.status || '—'
                  }}</span
                >
              </td>
              <td class="p-3">
                <div
                  class="flex items-center gap-1 text-blue-700 dark:text-blue-200"
                >
                  <button
                    v-if="editable"
                    type="button"
                    class="rounded-lg p-2 hover:bg-blue-100"
                    data-edit
                    :title="tr('EDIT')"
                    :aria-label="tr('EDIT') + ' ' + row.name"
                    @click="$emit('edit', row)"
                  >
                    <span class="i-lucide-pencil size-4" />
                  </button>
                  <button
                    type="button"
                    class="rounded-lg p-2 hover:bg-blue-100"
                    :title="tr('MEMBERS')"
                    :aria-label="tr('MEMBERS') + ' ' + row.name"
                    @click="$emit('links', row)"
                  >
                    <span class="i-lucide-link size-4" />
                  </button>
                  <details>
                    <summary
                      class="cursor-pointer list-none p-2"
                      :aria-label="tr('DETAILS')"
                    >
                      <span class="i-lucide-ellipsis-vertical size-4" />
                    </summary>
                    <div
                      class="max-w-64 p-2 text-xs text-slate-700 dark:text-slate-100"
                    >
                      {{ row.unit_name }} · {{ row.code }}<slot :row="row" />
                    </div>
                  </details>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <p class="text-xs text-slate-600 dark:text-slate-300">
        {{ t('JRC_CONTACT_CENTER.ADMIN.LOCAL_ONLY') }}
      </p>
      <footer
        v-if="meta.total"
        class="flex flex-wrap items-center gap-2 text-xs"
      >
        {{ tr('COUNT', { count: meta.total }) }}
        <button
          type="button"
          :disabled="page <= 1 || busy"
          :aria-label="tr('PREV')"
          class="ml-auto p-2 disabled:opacity-40"
          @click="$emit('page', page - 1)"
        >
          <span class="i-lucide-chevron-left size-4" /></button
        ><strong class="rounded-lg bg-blue-700 px-3 py-2 text-white">{{
          page
        }}</strong>
        <button
          type="button"
          :disabled="page >= meta.pages || busy"
          :aria-label="tr('NEXT')"
          class="p-2 disabled:opacity-40"
          @click="$emit('page', page + 1)"
        >
          <span class="i-lucide-chevron-right size-4" />
        </button>
      </footer>
    </div>
  </section>
</template>
