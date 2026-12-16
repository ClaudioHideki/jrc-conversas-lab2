<script setup>
import { computed, onMounted, ref } from 'vue';
import { useCultureTranslations } from './translations';
import { apiRoot, request, session } from './client';
import NativeLogin from './NativeLogin.vue';
import ManualReading from './ManualReading.vue';
import Administration from './Administration.vue';

const props = defineProps({
  accountId: { type: Number, default: null },
  view: { type: String, default: 'catalog' },
});
const emit = defineEmits(['navigate']);
const { t } = useCultureTranslations();
const accounts = ref([]);
const selected = ref(null);
const entries = ref([]);
const standaloneView = ref('catalog');
const readingView = ref('manual');
const status = ref('loading');
const error = ref('');
const dark = ref(
  window.matchMedia?.('(prefers-color-scheme: dark)').matches ?? false
);
const embedded = computed(() => props.accountId !== null);
const view = computed(() =>
  embedded.value ? props.view : standaloneView.value
);
const account = computed(() =>
  accounts.value.find(item => item.id === selected.value)
);
const base = computed(() => (account.value ? apiRoot(account.value.id) : ''));
const showNavigation = computed(() => view.value !== 'new');

function expired() {
  status.value = embedded.value ? 'expired' : 'login';
  accounts.value = [];
  selected.value = null;
  entries.value = [];
}

async function refresh() {
  const requested = base.value;
  if (!requested) return;
  error.value = '';
  try {
    const result = await request(`${requested}/manuals`);
    if (base.value === requested) entries.value = result.entries;
  } catch (failure) {
    if (base.value !== requested) return;
    if (failure.status === 401) expired();
    else error.value = 'error';
  }
}

function choose(id) {
  selected.value = id;
  entries.value = [];
  readingView.value = 'manual';
  standaloneView.value = 'catalog';
  refresh();
}

function enter(items) {
  accounts.value = items;
  const id = props.accountId ?? items[0]?.id;
  if (!items.some(item => item.id === id)) {
    status.value = 'forbidden';
    return;
  }
  status.value = 'ready';
  choose(id);
}

async function load() {
  status.value = 'loading';
  try {
    enter((await session()).accounts);
  } catch (failure) {
    if (failure.status === 401) expired();
    else status.value = failure.status === 403 ? 'forbidden' : 'error';
  }
}

function navigate(screen) {
  if (embedded.value) emit('navigate', screen);
  else standaloneView.value = screen;
}

onMounted(load);
</script>

<template>
  <div
    :class="[
      embedded
        ? 'min-h-full w-full bg-n-solid-2'
        : 'font-default min-h-screen bg-n-solid-2',
      { dark: !embedded && dark },
    ]"
    class="min-w-0 text-n-slate-12"
  >
    <main
      class="mx-auto grid w-full max-w-[100rem] min-w-0 gap-4 px-4 py-4 lg:px-6"
    >
      <header
        v-if="showNavigation"
        class="flex flex-wrap items-center justify-between gap-3"
      >
        <div class="flex min-w-0 items-center gap-3">
          <span
            class="grid size-11 shrink-0 place-items-center rounded-lg bg-blue-700 text-white"
          >
            <span class="i-lucide-files size-5" aria-hidden="true" />
          </span>
          <div>
            <h1 class="text-xl font-bold leading-tight sm:text-2xl">
              {{ t(view === 'catalog' ? 'title' : 'admin') }}
            </h1>
            <p v-if="view === 'catalog'" class="text-sm text-n-slate-11">
              {{ t('catalog_subtitle') }}
            </p>
          </div>
        </div>
        <div class="flex flex-wrap items-center gap-2">
          <template v-if="account?.administrator">
            <button
              type="button"
              class="inline-flex items-center gap-2 rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2 text-sm font-medium hover:bg-n-solid-3"
              @click="
                navigate(view === 'catalog' ? 'administration' : 'catalog')
              "
            >
              <span class="i-lucide-settings size-4" aria-hidden="true" />
              {{ t(view === 'catalog' ? 'admin' : 'manual') }}
            </button>
            <button
              type="button"
              class="inline-flex items-center gap-2 rounded-lg bg-blue-700 px-3 py-2 text-sm font-semibold text-white"
              @click="navigate('new')"
            >
              <span class="i-lucide-plus size-4" aria-hidden="true" />
              {{ t('new_document') }}
            </button>
          </template>
          <select
            v-if="!embedded && accounts.length > 1"
            :aria-label="t('account')"
            :value="selected"
            class="max-w-44 rounded-lg border border-n-weak bg-n-solid-1 px-2 py-2 text-sm"
            @change="choose(Number($event.target.value))"
          >
            <option v-for="item in accounts" :key="item.id" :value="item.id">
              {{ item.name }}
            </option>
          </select>
          <button
            v-if="!embedded"
            type="button"
            class="rounded-lg border border-n-weak px-3 py-2 text-sm"
            :aria-pressed="dark"
            @click="dark = !dark"
          >
            {{ t(dark ? 'light' : 'dark') }}
          </button>
        </div>
      </header>
      <template v-if="status === 'ready'">
        <p v-if="error" class="text-n-ruby-11" role="alert">{{ t(error) }}</p>
        <ManualReading
          v-if="view === 'catalog'"
          :base="base"
          :entries="entries"
          :history="readingView === 'history'"
          :pending-only="readingView === 'my_pendings'"
          @change-view="readingView = $event"
          @changed="refresh"
          @expired="expired"
        />
        <template v-else-if="account?.administrator">
          <div
            v-if="view === 'new'"
            class="flex items-center gap-2 text-sm text-n-slate-11"
          >
            <button
              type="button"
              class="font-medium text-n-blue-11"
              @click="navigate('catalog')"
            >
              {{ t('title') }}
            </button>
            <span class="i-lucide-chevron-right size-4" aria-hidden="true" />
            {{ t('new_document') }}
          </div>
          <Administration
            :key="`${base}:${view}`"
            :base="base"
            :create-document="view === 'new'"
            @close-document="navigate('administration')"
            @changed="refresh"
            @expired="expired"
          />
        </template>
        <div v-else class="grid justify-items-start gap-3">
          <p role="alert">{{ t('forbidden_admin') }}</p>
          <button
            type="button"
            class="text-n-blue-11"
            @click="navigate('catalog')"
          >
            {{ t('back') }}
          </button>
        </div>
      </template>
      <NativeLogin v-else-if="status === 'login'" @authenticated="enter" />
      <div v-else class="grid justify-items-start gap-3" role="status">
        <p>{{ t(status) }}</p>
        <button
          v-if="status !== 'loading'"
          type="button"
          class="rounded-lg border border-n-weak px-3 py-2"
          @click="load"
        >
          {{ t('retry') }}
        </button>
        <button
          v-if="!embedded && status === 'forbidden'"
          type="button"
          class="rounded-lg border border-n-weak px-3 py-2"
          @click="status = 'login'"
        >
          {{ t('another_account') }}
        </button>
      </div>
    </main>
  </div>
</template>
