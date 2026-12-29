<script setup>
import { computed, ref } from 'vue';
import { usePabxCatalogLabel } from './usePabxCatalogLabel';

const props = defineProps({
  directories: { type: Object, required: true },
  resource: { type: String, required: true },
});
const label = usePabxCatalogLabel();
const query = ref('');
const normalize = value =>
  String(value).normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();
const lists = computed(() => {
  const term = normalize(query.value.trim());
  return ['times', 'custom_groups']
    .filter(key => props.directories[key])
    .map(key => {
      const { state, items } = props.directories[key];
      const ready = items.filter(row => row.configured).length;
      return {
        key,
        state,
        total: items.length,
        ready,
        rows: items.filter(row =>
          normalize(row.name + ' #' + row.id).includes(term)
        ),
      };
    });
});
</script>

<template>
  <details
    :open="resource === 'hours'"
    class="rounded-xl border border-blue-100 bg-blue-50/40 p-3 dark:border-blue-900 dark:bg-slate-900"
  >
    <summary
      class="cursor-pointer font-semibold text-blue-800 dark:text-blue-200"
    >
      {{ label('ROUTE_SUPPLEMENT') }}
    </summary>
    <p class="my-2 text-xs">{{ label('ROUTE_NOTE') }}</p>
    <input
      v-model="query"
      data-route-filter
      type="search"
      :aria-label="label('ROUTE_FILTER')"
      :placeholder="label('ROUTE_FILTER')"
      class="!mb-3 w-full rounded-lg border border-blue-200 bg-white p-2 text-sm sm:max-w-sm dark:bg-slate-950"
    />
    <div class="grid gap-3" :class="{ 'lg:grid-cols-2': lists.length > 1 }">
      <section
        v-for="list in lists"
        :key="list.key"
        :data-directory="list.key"
        class="min-w-0 rounded-lg border border-blue-100 bg-white p-3 dark:border-blue-900 dark:bg-slate-950"
      >
        <h4 class="flex items-center gap-2 font-semibold">
          <span
            :class="list.key === 'times' ? 'i-lucide-clock' : 'i-lucide-layers'"
            class="size-4 text-blue-600"
          />
          {{ label(list.key === 'times' ? 'ROUTE_TIMES' : 'ROUTE_GROUPS') }}
          <span v-if="list.state === 'ok'" class="ml-auto">{{
            list.total
          }}</span>
        </h4>
        <p
          v-if="list.state !== 'ok'"
          class="mt-2 text-xs text-amber-800 dark:text-amber-200"
          role="alert"
        >
          {{ label('ROUTE_UNAVAILABLE') }}
        </p>
        <template v-else>
          <p class="my-2 text-xs text-slate-600 dark:text-slate-300">
            {{
              label('ROUTE_COUNTS', {
                ready: list.ready,
                pending: list.total - list.ready,
              })
            }}
          </p>
          <ul
            class="m-0 max-h-60 list-none divide-y divide-blue-100 overflow-auto p-0 dark:divide-blue-900"
          >
            <li
              v-for="item in list.rows"
              :key="item.id"
              class="flex flex-wrap items-center justify-between gap-1 py-2 text-xs"
            >
              <span class="break-words font-medium">
                {{ item.name + ' · #' + item.id }}
              </span>
              <span
                class="rounded-full px-2 py-1"
                :class="
                  item.configured
                    ? 'bg-emerald-50 text-emerald-800'
                    : 'bg-amber-50 text-amber-900'
                "
              >
                {{ label(item.configured ? 'ROUTE_OK' : 'ROUTE_PENDING') }}
              </span>
            </li>
          </ul>
          <p v-if="!list.rows.length" class="text-xs">
            {{ label('ROUTE_EMPTY') }}
          </p>
        </template>
      </section>
    </div>
  </details>
</template>
