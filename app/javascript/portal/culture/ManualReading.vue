<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { filePath, formatDate, request } from './client';
import ManualDocument from './ManualDocument.vue';
import groupBrand from './jrc-culture-group.jpg';

const props = defineProps({
  base: { type: String, required: true },
  entries: { type: Array, required: true },
  history: Boolean,
  pendingOnly: Boolean,
});
const emit = defineEmits(['changed', 'expired']);
const { t } = useI18n();
const selected = ref(null);
const selectedPdfId = ref(null);
const pdfs = computed(
  () => selected.value?.files.filter(file => file.kind === 'pdf') ?? []
);
const selectedPdf = computed(
  () =>
    pdfs.value.find(file => file.id === selectedPdfId.value) || pdfs.value[0]
);
const busy = ref(false);
const outcome = ref('');
const error = ref('');
const content = ref('');
const contentStatus = ref('');
const search = ref('');
const category = ref('');
const unit = ref('');
const page = ref(1);
const perPage = 10;
const current = computed(() => props.entries.filter(entry => entry.current));
const pending = computed(() =>
  current.value.filter(entry => !entry.confirmed_at)
);
const documents = computed(() => [
  ...new Map(current.value.map(entry => [entry.id, entry])).values(),
]);
const month = new Intl.DateTimeFormat('pt-BR', {
  month: '2-digit',
  year: 'numeric',
  timeZone: 'America/Sao_Paulo',
});
const updatedThisMonth = computed(
  () =>
    documents.value.filter(
      entry =>
        entry.published_at &&
        month.format(new Date(entry.published_at)) === month.format(new Date())
    ).length
);
const upcomingReviews = computed(
  () =>
    documents.value.filter(entry => {
      if (!entry.review_on) return false;
      const review = new Date(`${entry.review_on}T23:59:59-03:00`).getTime();
      const now = Date.now();
      return review >= now && review <= now + 30 * 86400000;
    }).length
);
const previous = computed(() =>
  props.entries.filter(entry => !entry.current && entry.confirmed_at)
);
const rows = computed(() => {
  if (props.history) return [...current.value, ...previous.value];
  return props.pendingOnly ? pending.value : current.value;
});
const units = computed(() =>
  [...new Set(rows.value.map(entry => entry.unit))].sort((a, b) =>
    a.localeCompare(b, 'pt-BR')
  )
);
const normalize = value =>
  value
    .normalize('NFD')
    .replace(/\p{Diacritic}/gu, '')
    .toLowerCase();
const filtered = computed(() => {
  const term = normalize(search.value.trim());
  return rows.value.filter(
    entry =>
      (!category.value || (entry.category || 'manual') === category.value) &&
      (!unit.value || entry.unit === unit.value) &&
      (!term ||
        normalize(
          [
            entry.title,
            entry.document_code,
            entry.description,
            entry.department,
          ]
            .filter(Boolean)
            .join(' ')
        ).includes(term))
  );
});
const pages = computed(() =>
  Math.max(1, Math.ceil(filtered.value.length / perPage))
);
const visibleRows = computed(() =>
  filtered.value.slice((page.value - 1) * perPage, page.value * perPage)
);
watch([search, category, unit], () => {
  page.value = 1;
});
watch(pages, total => {
  page.value = Math.min(page.value, total);
});
const button =
  'rounded-lg border border-n-weak px-3 py-2 font-medium hover:bg-n-solid-3';
const url = (entry, file, download = false) =>
  filePath(props.base, entry.id, file.kind, { assetId: file.id, download });

async function select(entry) {
  selected.value = entry;
  selectedPdfId.value = null;
  error.value = '';
  outcome.value = '';
  content.value = '';
  contentStatus.value = '';
  if (!entry.has_content) return;

  contentStatus.value = 'loading';
  try {
    const result = await request(`${props.base}/versions/${entry.id}/content`);
    if (selected.value === entry) {
      content.value = result.content;
      contentStatus.value = '';
    }
  } catch (failure) {
    if (selected.value !== entry) return;
    if (failure.status === 401) emit('expired');
    contentStatus.value = 'document_error';
  }
}

async function confirm() {
  const entry = selected.value;
  if (
    !entry ||
    busy.value ||
    contentStatus.value ||
    entry.confirmed_at ||
    !entry.current
  )
    return;
  busy.value = true;
  error.value = '';
  try {
    const result = await request(`${props.base}/versions/${entry.id}/confirm`, {
      method: 'POST',
      body: { grant_id: entry.grant_id },
    });
    selected.value = result;
    outcome.value = 'success';
    emit('changed');
  } catch (failure) {
    if (failure.status === 401) emit('expired');
    error.value = failure.status === 409 ? 'unauthorized_version' : 'error';
  } finally {
    busy.value = false;
  }
}
</script>

<template>
  <section
    v-if="selected"
    class="grid min-w-0 gap-4"
    :aria-label="t('read_title')"
  >
    <button :class="button" class="justify-self-start" @click="selected = null">
      {{ t('back') }}
    </button>
    <header
      class="grid overflow-hidden rounded-2xl border border-[#a8c8ee] bg-gradient-to-br from-[#cfe4ff] to-[#eaf4ff] sm:grid-cols-[minmax(0,1fr)_clamp(10rem,25%,16rem)] dark:border-n-weak dark:from-n-solid-2 dark:to-n-solid-3"
    >
      <div class="min-w-0 self-center p-5 sm:p-8">
        <h2 class="break-words text-2xl font-bold tracking-tight sm:text-4xl">
          {{ selected.title }}
        </h2>
        <p class="mt-2 text-sm text-n-slate-11">
          {{ t('published', { number: selected.number }) }} ·
          {{ selected.unit }}
        </p>
        <p
          v-if="selected.description"
          class="mt-2 whitespace-pre-wrap break-words"
        >
          {{ selected.description }}
        </p>
      </div>
      <div
        class="relative order-first h-36 overflow-hidden bg-[#0b225a] sm:order-last sm:aspect-[760/618] sm:h-auto"
      >
        <img
          :src="groupBrand"
          alt="Grupo JRC"
          class="absolute -left-[23.16%] top-0 h-full w-[123.16%] max-w-none object-cover object-[left_64%] [clip-path:inset(0_0_0_18.8%)] sm:object-[left_48%]"
        />
      </div>
    </header>
    <div
      class="grid min-w-0 items-start gap-4 lg:grid-cols-[minmax(0,1fr)_16rem]"
    >
      <article
        class="min-w-0 overflow-hidden rounded-xl border border-[#bfd6ef] bg-[#f3f8ff] dark:border-n-weak dark:bg-n-solid-1"
      >
        <header
          class="flex flex-wrap items-center justify-between gap-2 border-b border-[#bfd6ef] bg-[#e2efff] px-4 py-3 dark:border-n-weak dark:bg-n-solid-3"
        >
          <h3 class="font-semibold">{{ t('reading') }}</h3>
          <div
            class="flex flex-wrap gap-x-4 gap-y-2 text-sm font-medium text-n-blue-11"
          >
            <a
              v-for="file in selected.files"
              :key="file.id ?? file.kind"
              :href="url(selected, file, file.kind === 'pdf')"
              class="break-all"
            >
              {{ file.filename || t(file.kind) }}
            </a>
            <a
              v-if="selectedPdf"
              :href="url(selected, selectedPdf)"
              target="_blank"
              rel="noopener noreferrer"
            >
              {{ t('view_file') }}
            </a>
          </div>
        </header>
        <p v-if="contentStatus" class="p-4 text-sm" role="status">
          {{ t(contentStatus) }}
          <button
            v-if="contentStatus === 'document_error'"
            :class="button"
            @click="select(selected)"
          >
            {{ t('retry') }}
          </button>
        </p>
        <div
          v-if="content"
          class="whitespace-pre-wrap break-words p-5 leading-relaxed"
        >
          {{ content }}
        </div>
        <label v-if="pdfs.length > 1" class="grid gap-1 p-3 text-sm">
          {{ t('choose_pdf') }}
          <select
            :value="selectedPdf?.id"
            class="w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
            @change="selectedPdfId = Number($event.target.value)"
          >
            <option v-for="file in pdfs" :key="file.id" :value="file.id">
              {{ file.filename }}
            </option>
          </select>
        </label>
        <ManualDocument
          v-if="selectedPdf"
          :key="url(selected, selectedPdf)"
          :src="url(selected, selectedPdf)"
          @expired="emit('expired')"
        />
      </article>
      <aside
        class="rounded-xl border border-[#abc9ed] bg-[#f3f8ff] p-4 lg:sticky lg:top-4 dark:border-n-weak dark:bg-n-solid-1"
      >
        <h3 class="font-semibold">{{ t('history') }}</h3>
        <p v-if="selected.confirmed_at" class="mt-3 font-medium text-n-teal-11">
          {{ t('confirmed') }} · {{ formatDate(selected.confirmed_at) }}
        </p>
        <template v-else-if="selected.current">
          <p
            class="mt-3 inline-block rounded-md bg-n-amber-3 px-2 py-1 text-sm font-medium text-n-amber-11"
          >
            {{ t('reading_pending') }}
          </p>
          <p class="mt-3 text-sm text-n-slate-11">
            {{ t('reading_confirm_hint') }}
          </p>
          <button
            class="mt-4 min-h-11 w-full rounded-lg bg-blue-700 px-3 py-2.5 font-semibold text-white disabled:opacity-50"
            :disabled="busy || Boolean(contentStatus)"
            @click="confirm"
          >
            {{ t(busy ? 'busy' : 'confirm') }}
          </button>
        </template>
        <p v-if="outcome" class="mt-3 text-sm text-n-teal-11" role="status">
          {{ t(outcome) }}
        </p>
        <p v-if="error" class="mt-3 text-sm text-n-ruby-11" role="alert">
          {{ t(error) }}
        </p>
      </aside>
    </div>
  </section>
  <section v-else class="grid min-w-0 gap-4">
    <dl class="grid grid-cols-2 gap-3 lg:grid-cols-4">
      <div class="rounded-xl bg-n-blue-3 p-3 text-n-blue-11">
        <dt class="text-sm">{{ t('current') }}</dt>
        <dd class="text-2xl font-bold tabular-nums">{{ documents.length }}</dd>
      </div>
      <div class="rounded-xl bg-n-amber-3 p-3 text-n-amber-11">
        <dt class="text-sm">{{ t('my_pendings') }}</dt>
        <dd class="text-2xl font-bold tabular-nums">{{ pending.length }}</dd>
      </div>
      <div class="rounded-xl bg-n-teal-3 p-3 text-n-teal-11">
        <dt class="text-sm">{{ t('updated_this_month') }}</dt>
        <dd class="text-2xl font-bold tabular-nums">{{ updatedThisMonth }}</dd>
      </div>
      <div class="rounded-xl bg-n-iris-3 p-3 text-n-iris-11">
        <dt class="text-sm">{{ t('upcoming_reviews') }}</dt>
        <dd class="text-2xl font-bold tabular-nums">{{ upcomingReviews }}</dd>
      </div>
    </dl>
    <div class="flex flex-wrap gap-2" role="group" :aria-label="t('category')">
      <button
        v-for="type in ['', 'manual', 'procedure', 'policy', 'template']"
        :key="type"
        type="button"
        :class="[
          button,
          type === category ? 'bg-n-blue-3 text-n-blue-11' : 'bg-n-solid-1',
        ]"
        class="text-sm"
        :aria-pressed="type === category"
        @click="category = type"
      >
        {{ t(type ? `categories.${type}` : 'all_categories') }}
      </button>
    </div>
    <div class="grid gap-2 sm:grid-cols-[minmax(0,2fr)_minmax(0,1fr)]">
      <input
        v-model="search"
        type="search"
        :placeholder="t('document_search')"
        :aria-label="t('document_search')"
        :class="button"
        class="min-w-0 bg-n-solid-1"
      />
      <select
        v-model="unit"
        :class="button"
        class="min-w-0 bg-n-solid-1"
        :aria-label="t('unit')"
      >
        <option value="">{{ t('all_units') }}</option>
        <option v-for="item in units" :key="item">{{ item }}</option>
      </select>
    </div>
    <div
      class="grid min-w-0 content-start gap-4 xl:grid-cols-[minmax(0,1fr)_17rem]"
    >
      <section
        class="min-w-0 self-start rounded-xl border border-n-weak bg-n-solid-1"
      >
        <h2 class="border-b border-n-weak px-4 py-3 font-semibold">
          {{ t(history ? 'history' : pendingOnly ? 'my_pendings' : 'library') }}
        </h2>
        <p v-if="!visibleRows.length" class="p-5 text-sm text-n-slate-11">
          {{
            t(
              rows.length
                ? 'empty'
                : history
                  ? 'history_empty'
                  : pendingOnly
                    ? 'pending_empty'
                    : 'manual_empty'
            )
          }}
        </p>
        <ul v-else class="divide-y divide-n-weak">
          <li
            v-for="entry in visibleRows"
            :key="`${entry.id}:${entry.grant_id}`"
            class="grid items-center gap-2 px-4 py-3 sm:grid-cols-[minmax(0,2fr)_minmax(0,1fr)_minmax(0,1fr)_auto]"
          >
            <div class="flex min-w-0 items-start gap-2">
              <span
                class="grid size-8 shrink-0 place-items-center rounded-md bg-n-blue-3 text-n-blue-11"
              >
                <span class="i-lucide-file-text size-4" aria-hidden="true" />
              </span>
              <div class="min-w-0">
                <h3 class="break-words font-semibold">{{ entry.title }}</h3>
                <p class="break-words text-xs text-n-slate-11">
                  {{
                    [entry.document_code, entry.unit, entry.department]
                      .filter(Boolean)
                      .join(' · ')
                  }}
                </p>
              </div>
            </div>
            <div class="text-xs text-n-slate-11">
              <p>{{ t('published', { number: entry.number }) }}</p>
              <time v-if="entry.published_at" :datetime="entry.published_at">{{
                formatDate(entry.published_at)
              }}</time>
            </div>
            <p
              class="text-xs font-semibold"
              :class="entry.confirmed_at ? 'text-n-teal-11' : 'text-n-amber-11'"
            >
              {{ t(entry.confirmed_at ? 'confirmed' : 'reading_pending') }}
            </p>
            <button
              :class="button"
              class="justify-self-start text-sm text-n-blue-11"
              @click="select(entry)"
            >
              {{ t('read') }}
            </button>
          </li>
        </ul>
        <nav
          v-if="pages > 1"
          class="flex items-center justify-between gap-2 border-t border-n-weak px-4 py-2 text-sm"
          :aria-label="t('library')"
        >
          <button :class="button" :disabled="page === 1" @click="page -= 1">
            {{ t('previous') }}
          </button>
          <span>{{ t('pages', { page, pages }) }}</span>
          <button :class="button" :disabled="page === pages" @click="page += 1">
            {{ t('next') }}
          </button>
        </nav>
      </section>
      <aside
        v-if="!history && !pendingOnly"
        class="self-start rounded-xl border border-n-weak bg-n-solid-1 p-3"
      >
        <h2
          class="rounded-lg bg-n-amber-3 px-3 py-2 font-semibold text-n-amber-11"
        >
          {{ t('my_pendings') }} · {{ pending.length }}
        </h2>
        <p v-if="!pending.length" class="p-3 text-sm text-n-slate-11">
          {{ t('pending_empty') }}
        </p>
        <ul v-else class="divide-y divide-n-weak">
          <li
            v-for="entry in pending.slice(0, 3)"
            :key="`${entry.id}:${entry.grant_id}`"
            class="grid gap-2 px-2 py-3"
          >
            <p class="break-words text-sm font-medium">{{ entry.title }}</p>
            <button
              :class="button"
              class="justify-self-start text-xs text-n-blue-11"
              @click="select(entry)"
            >
              {{ t('read') }}
            </button>
          </li>
        </ul>
      </aside>
    </div>
  </section>
</template>
