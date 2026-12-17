<script setup>
import { computed, ref, watch } from 'vue';
import { useCultureTranslations } from './translations';
import { filePath, formatDate, request } from './client';
import ManualDocument from './ManualDocument.vue';
import AwarenessSignature from './AwarenessSignature.vue';
import groupBrand from './jrc-culture-group.jpg';

const props = defineProps({
  base: { type: String, required: true },
  entries: { type: Array, required: true },
  history: Boolean,
  pendingOnly: Boolean,
});
const emit = defineEmits(['changed', 'expired', 'changeView']);
const { t } = useCultureTranslations();
const selected = ref(null);
const signatureDialog = ref(null);
const selectedPdfId = ref(null);
const videos = computed(
  () => selected.value?.files.filter(file => file.kind === 'mp4') ?? []
);
const confirmsVideoOnly = computed(
  () =>
    videos.value.length > 0 &&
    !selected.value.has_content &&
    selected.value.files.every(file => file.kind === 'mp4')
);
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
const perPage = 8;

const company = ref('');
const department = ref('');
const moreFilters = ref(false);
const readingStatus = ref('');
const updatedOnly = ref(false);
const layout = ref('list');
const layouts = [
  { value: 'list', icon: 'i-lucide-list' },
  { value: 'grid', icon: 'i-lucide-layout-grid' },
];
const columns =
  'lg:grid-cols-[minmax(0,2.2fr)_minmax(0,1fr)_minmax(0,0.5fr)_minmax(0,0.8fr)_minmax(0,1.2fr)_auto]';
const control =
  'min-w-0 rounded-lg border border-n-weak bg-n-solid-1 px-2.5 py-2 text-sm disabled:opacity-50';
const shortDate = new Intl.DateTimeFormat('pt-BR', {
  dateStyle: 'short',
  timeZone: 'America/Sao_Paulo',
});
const fileBadges = {
  pdf: { label: 'PDF', tone: 'bg-n-ruby-9 text-white' },
  docx: { label: 'DOC', tone: 'bg-n-blue-9 text-white' },
  mp4: { label: 'MP4', tone: 'bg-n-iris-9 text-white' },
  xlsx: { label: 'XLS', tone: 'bg-n-teal-9 text-white' },
  pptx: { label: 'PPT', tone: 'bg-n-amber-9 text-n-slate-12' },
  text: { label: 'TXT', tone: 'bg-n-blue-3 text-n-blue-11' },
};

function fileBadge(entry) {
  return fileBadges[entry.files[0]?.kind] || fileBadges.text;
}

function changeView(nextView) {
  category.value = '';
  updatedOnly.value = false;
  emit('changeView', nextView);
}

function chooseCategory(type) {
  changeView('manual');
  category.value = type;
}

function showRecent() {
  changeView('manual');
  moreFilters.value = true;
  updatedOnly.value = true;
}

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
function updatedRecently(entry) {
  return (
    entry.published_at &&
    month.format(new Date(entry.published_at)) === month.format(new Date())
  );
}
const updatedThisMonth = computed(
  () => documents.value.filter(updatedRecently).length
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
const stats = computed(() => [
  {
    label: 'document_count',
    value: documents.value.length,
    icon: 'i-lucide-file-text',
    tone: 'bg-n-blue-3 text-n-blue-11',
  },
  {
    label: 'my_pendings',
    value: pending.value.length,
    icon: 'i-lucide-book-open',
    tone: 'bg-n-amber-3 text-n-amber-11',
  },
  {
    label: 'updated_this_month',
    value: updatedThisMonth.value,
    icon: 'i-lucide-refresh-cw',
    tone: 'bg-n-teal-3 text-n-teal-11',
  },
  {
    label: 'upcoming_reviews',
    value: upcomingReviews.value,
    icon: 'i-lucide-calendar-days',
    tone: 'bg-n-iris-3 text-n-iris-11',
  },
]);
const previous = computed(() =>
  props.entries.filter(entry => !entry.current && entry.confirmed_at)
);
const rows = computed(() => {
  if (props.history)
    return [
      ...current.value.filter(entry => entry.confirmed_at),
      ...previous.value,
    ];
  return props.pendingOnly ? pending.value : current.value;
});
const filterOptions = key =>
  [...new Set(rows.value.map(entry => entry[key]).filter(Boolean))].sort(
    (a, b) => a.localeCompare(b, 'pt-BR')
  );
const units = computed(() => filterOptions('unit'));
const companies = computed(() => filterOptions('company'));
const departments = computed(() => filterOptions('department'));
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
      (!company.value || entry.company === company.value) &&
      (!department.value || entry.department === department.value) &&
      (!updatedOnly.value || updatedRecently(entry)) &&
      (!readingStatus.value ||
        Boolean(entry.confirmed_at) ===
          (readingStatus.value === 'confirmed')) &&
      (!term ||
        normalize(
          [
            entry.title,
            entry.document_code,
            entry.description,
            entry.tags,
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
watch(
  [
    search,
    category,
    unit,
    company,
    department,
    updatedOnly,
    readingStatus,
    () => props.history,
    () => props.pendingOnly,
  ],
  () => {
    page.value = 1;
  }
);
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

function openSignature() {
  error.value = '';
  signatureDialog.value.open();
}

async function confirm(method, strokes, saveSignature, photo) {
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
    const fields = {
      grant_id: entry.grant_id,
      signature_method: method,
      signature_strokes: strokes,
      ...(saveSignature ? { save_signature: true } : {}),
    };
    let body = fields;
    if (photo) {
      body = new FormData();
      Object.entries(fields).forEach(([key, value]) => {
        if (value !== undefined) {
          body.append(
            key,
            key === 'signature_strokes' ? JSON.stringify(value) : value
          );
        }
      });
      body.append('document_photo', photo);
    }
    const result = await request(`${props.base}/versions/${entry.id}/confirm`, {
      method: 'POST',
      body,
    });
    selected.value = result;
    signatureDialog.value?.close();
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
  <AwarenessSignature
    ref="signatureDialog"
    :base="base"
    :evidence-mode="selected?.evidence_mode"
    :busy="busy"
    :error="error"
    @sign="confirm"
  />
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
              :href="url(selected, file, ['pdf', 'mp4'].includes(file.kind))"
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
        <figure
          v-for="video in videos"
          :key="url(selected, video)"
          class="grid gap-2 p-3"
        >
          <figcaption class="break-words text-sm font-medium">
            {{ video.filename }}
          </figcaption>
          <video
            :src="url(selected, video)"
            :aria-label="video.filename"
            class="aspect-video max-h-[65vh] w-full rounded-lg bg-black"
            controls
            playsinline
            preload="none"
          >
            {{ t('video_unavailable') }}
          </video>
        </figure>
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
        <a
          v-if="selected.confirmed_at && selected.participation_id"
          class="mt-2 inline-flex font-semibold text-n-blue-11 underline"
          :href="`${base}/confirmations/${selected.participation_id}/receipt`"
        >
          {{ t('receipt_download') }}
        </a>
        <template v-else-if="selected.current">
          <p
            v-if="selected.reading_due_on"
            class="mb-2 text-sm text-n-slate-11"
          >
            {{
              t('reading_due_on', {
                date: shortDate.format(
                  new Date(`${selected.reading_due_on}T12:00:00-03:00`)
                ),
              })
            }}
          </p>
          <p
            class="mt-3 inline-block rounded-md bg-n-amber-3 px-2 py-1 text-sm font-medium text-n-amber-11"
          >
            {{ t('reading_pending') }}
          </p>
          <p class="mt-3 text-sm text-n-slate-11">
            {{
              t(videos.length ? 'video_confirm_hint' : 'reading_confirm_hint')
            }}
          </p>
          <button
            class="mt-4 min-h-11 w-full rounded-lg bg-blue-700 px-3 py-2.5 font-semibold text-white disabled:opacity-50"
            :disabled="busy || Boolean(contentStatus)"
            @click="openSignature"
          >
            {{
              t(
                busy
                  ? 'busy'
                  : videos.length
                    ? confirmsVideoOnly
                      ? 'confirm_video'
                      : 'confirm_video_and_content'
                    : 'confirm'
              )
            }}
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
  <section v-else class="grid min-w-0 gap-3">
    <dl class="grid grid-cols-2 gap-2.5 xl:grid-cols-4">
      <div
        v-for="stat in stats"
        :key="stat.label"
        class="flex min-w-0 items-center gap-3 rounded-xl border border-n-weak px-3 py-2.5"
        :class="stat.tone"
      >
        <span
          class="grid size-10 shrink-0 place-items-center rounded-lg bg-n-solid-1"
        >
          <span class="size-5" :class="stat.icon" aria-hidden="true" />
        </span>
        <div class="min-w-0">
          <dt class="text-xs font-semibold">{{ t(stat.label) }}</dt>
          <dd class="mt-0.5 text-2xl font-bold leading-none tabular-nums">
            {{ stat.value }}
          </dd>
        </div>
      </div>
    </dl>

    <nav
      class="flex flex-wrap gap-1 border-b border-n-weak pb-2"
      :aria-label="t('category')"
    >
      <button
        v-for="type in ['', 'manual', 'procedure', 'policy', 'template']"
        :key="type"
        type="button"
        class="rounded-lg px-3 py-2 text-sm font-semibold"
        :class="
          !history && !pendingOnly && type === category
            ? 'bg-blue-700 text-white'
            : 'hover:bg-n-solid-3'
        "
        :aria-pressed="!history && !pendingOnly && type === category"
        @click="chooseCategory(type)"
      >
        {{ t(type ? `categories.${type}` : 'all_categories') }}
      </button>
      <button
        type="button"
        class="inline-flex items-center gap-2 rounded-lg px-3 py-2 text-sm font-semibold"
        :class="pendingOnly ? 'bg-blue-700 text-white' : 'hover:bg-n-solid-3'"
        :aria-pressed="pendingOnly"
        @click="changeView('my_pendings')"
      >
        {{ t('my_pendings') }}
        <span
          v-if="pending.length"
          class="rounded-full bg-n-ruby-9 px-1.5 text-xs text-white"
        >
          {{ pending.length }}
        </span>
      </button>
      <button
        type="button"
        class="rounded-lg px-3 py-2 text-sm font-semibold"
        :class="history ? 'bg-blue-700 text-white' : 'hover:bg-n-solid-3'"
        :aria-pressed="history"
        @click="changeView('history')"
      >
        {{ t('history') }}
      </button>
    </nav>

    <div
      class="grid min-w-0 gap-2 md:grid-cols-[minmax(0,2fr)_minmax(0,1fr)_minmax(0,1fr)_auto]"
    >
      <label
        class="flex min-w-0 items-center gap-2 rounded-lg border border-n-weak bg-n-solid-1 px-3"
      >
        <span
          class="i-lucide-search size-4 shrink-0 text-n-slate-11"
          aria-hidden="true"
        />
        <input
          v-model="search"
          type="search"
          :placeholder="t('document_search')"
          :aria-label="t('document_search')"
          class="min-w-0 flex-1 bg-transparent py-2 text-sm outline-none"
        />
      </label>
      <select v-model="company" :class="control" :aria-label="t('company')">
        <option value="">{{ t('all_companies') }}</option>
        <option v-for="item in companies" :key="item">{{ item }}</option>
      </select>
      <select
        v-model="department"
        :class="control"
        :aria-label="t('department')"
      >
        <option value="">{{ t('all_departments') }}</option>
        <option v-for="item in departments" :key="item">{{ item }}</option>
      </select>
      <button
        type="button"
        :class="control"
        class="inline-flex items-center justify-center gap-2"
        :aria-expanded="moreFilters"
        @click="moreFilters = !moreFilters"
      >
        <span class="i-lucide-list-filter size-4" aria-hidden="true" />
        {{ t('more_filters') }}
        <span v-if="unit || readingStatus || updatedOnly"
          >({{
            Number(Boolean(unit)) +
            Number(Boolean(readingStatus)) +
            Number(updatedOnly)
          }})</span
        >
      </button>
    </div>
    <div
      v-if="moreFilters"
      class="flex flex-wrap items-center gap-2 rounded-lg border border-n-weak bg-n-solid-1 p-2"
    >
      <select v-model="unit" :class="control" :aria-label="t('unit')">
        <option value="">{{ t('all_units') }}</option>
        <option v-for="item in units" :key="item">{{ item }}</option>
      </select>
      <select
        v-model="readingStatus"
        :class="control"
        :aria-label="t('my_reading')"
      >
        <option value="">{{ t('all_readings') }}</option>
        <option value="confirmed">{{ t('confirmed') }}</option>
        <option value="pending">{{ t('reading_pending') }}</option>
      </select>
      <label class="inline-flex items-center gap-2 px-2 text-sm">
        <input v-model="updatedOnly" type="checkbox" />
        {{ t('updated_this_month') }}
      </label>
    </div>

    <div
      class="grid min-w-0 items-start gap-3 xl:grid-cols-[minmax(0,3fr)_minmax(15rem,1fr)]"
      :class="{ 'xl:!grid-cols-1': history || pendingOnly }"
    >
      <section class="min-w-0 rounded-xl border border-n-weak bg-n-solid-1 p-3">
        <header class="flex flex-wrap items-center justify-between gap-2 pb-3">
          <h2 class="inline-flex items-center gap-2 text-base font-semibold">
            <span class="i-lucide-list size-5" aria-hidden="true" />
            {{
              t(history ? 'history' : pendingOnly ? 'my_pendings' : 'library')
            }}
          </h2>
          <div
            class="inline-flex gap-0.5 rounded-lg border border-n-weak p-0.5"
            :aria-label="t('display')"
            role="group"
          >
            <button
              v-for="option in layouts"
              :key="option.value"
              type="button"
              class="inline-flex items-center gap-1.5 rounded-md px-2.5 py-1.5 text-xs font-semibold"
              :class="
                layout === option.value ? 'bg-n-blue-3 text-n-blue-11' : ''
              "
              :aria-pressed="layout === option.value"
              @click="layout = option.value"
            >
              <span class="size-4" :class="option.icon" aria-hidden="true" />
              {{ t(option.value) }}
            </button>
          </div>
        </header>
        <p v-if="!visibleRows.length" class="p-4 text-sm text-n-slate-11">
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
        <template v-else>
          <div
            v-if="layout === 'list'"
            :class="columns"
            class="hidden rounded-md bg-n-solid-2 px-2 py-2 text-xs font-semibold text-n-slate-11 lg:grid"
            aria-hidden="true"
          >
            <span>{{ t('document') }}</span>
            <span>{{ t('department') }}</span>
            <span>{{ t('version') }}</span>
            <span>{{ t('updated_at') }}</span>
            <span>{{ t('my_reading') }}</span>
            <span>{{ t('actions') }}</span>
          </div>
          <ul
            :class="
              layout === 'list'
                ? 'divide-y divide-n-weak'
                : 'grid gap-3 sm:grid-cols-2'
            "
          >
            <li
              v-for="entry in visibleRows"
              :key="`${entry.id}:${entry.grant_id}`"
              class="min-w-0 gap-2 px-2 py-2.5"
              :class="
                layout === 'list'
                  ? ['grid items-center sm:grid-cols-2', columns]
                  : 'grid rounded-xl border border-n-weak bg-n-solid-2 p-3'
              "
            >
              <div
                class="flex min-w-0 items-center gap-2"
                :class="layout === 'list' ? 'sm:col-span-2 lg:col-span-1' : ''"
              >
                <span
                  class="grid size-8 shrink-0 place-items-center rounded-md text-[9px] font-bold"
                  :class="fileBadge(entry).tone"
                >
                  {{ fileBadge(entry).label }}
                </span>
                <div class="min-w-0">
                  <h3 class="break-words text-sm font-semibold leading-tight">
                    {{ entry.title }}
                  </h3>
                  <p class="break-words text-xs text-n-slate-11">
                    {{
                      [entry.document_code, entry.company || entry.unit]
                        .filter(Boolean)
                        .join(' · ')
                    }}
                  </p>
                </div>
              </div>
              <span
                v-if="entry.department"
                class="w-fit break-words rounded-md bg-n-iris-3 px-2 py-1 text-xs font-medium text-n-iris-11"
                >{{ entry.department }}</span
              >
              <span v-else class="text-xs text-n-slate-10">—</span>
              <span class="text-xs text-n-slate-11">{{
                t('version_compact', { number: entry.number })
              }}</span>
              <time
                v-if="entry.published_at"
                class="text-xs text-n-slate-11"
                :datetime="entry.published_at"
              >
                {{ shortDate.format(new Date(entry.published_at)) }}
              </time>
              <span v-else class="text-xs text-n-slate-10">—</span>
              <span
                class="inline-flex w-fit items-center gap-1 rounded-full px-1.5 py-1 text-xs font-medium leading-tight"
                :class="
                  entry.confirmed_at
                    ? 'bg-n-teal-3 text-n-teal-11'
                    : 'bg-n-amber-3 text-n-amber-11'
                "
              >
                <span
                  class="size-3.5 shrink-0"
                  :class="
                    entry.confirmed_at
                      ? 'i-lucide-circle-check'
                      : 'i-lucide-clock'
                  "
                  aria-hidden="true"
                />
                {{ t(entry.confirmed_at ? 'confirmed' : 'reading_pending') }}
              </span>
              <button
                type="button"
                class="justify-self-start rounded-md border border-n-blue-7 px-2.5 py-1 text-xs font-semibold text-n-blue-11 hover:bg-n-blue-3"
                @click="select(entry)"
              >
                {{ t('read_short') }}
              </button>
            </li>
          </ul>
          <footer
            class="mt-2 flex flex-wrap items-center justify-between gap-2 border-t border-n-weak pt-2 text-xs text-n-slate-11"
          >
            <span>{{
              t('result_count', {
                showing: visibleRows.length,
                total: filtered.length,
              })
            }}</span>
            <nav
              v-if="pages > 1"
              class="flex items-center gap-2"
              :aria-label="t('library')"
            >
              <button
                type="button"
                :class="control"
                :disabled="page === 1"
                @click="page -= 1"
              >
                {{ t('previous') }}
              </button>
              <span>{{ t('pages', { page, pages }) }}</span>
              <button
                type="button"
                :class="control"
                :disabled="page === pages"
                @click="page += 1"
              >
                {{ t('next') }}
              </button>
            </nav>
          </footer>
        </template>
      </section>

      <aside v-if="!history && !pendingOnly" class="grid min-w-0 gap-3">
        <section class="rounded-xl border border-n-weak bg-n-solid-1 p-2.5">
          <header
            class="flex items-center gap-2 rounded-lg bg-n-amber-3 p-2 text-n-amber-11"
          >
            <span
              class="i-lucide-triangle-alert size-5 shrink-0"
              aria-hidden="true"
            />
            <div>
              <h2 class="font-semibold leading-tight">
                {{ t('my_pendings') }}
              </h2>
              <p class="text-xs">
                {{
                  t(
                    'mandatory_count',
                    { count: pending.length },
                    pending.length
                  )
                }}
              </p>
            </div>
          </header>
          <p v-if="!pending.length" class="p-2 text-sm text-n-slate-11">
            {{ t('pending_empty') }}
          </p>
          <ul v-else class="divide-y divide-n-weak">
            <li
              v-for="entry in pending.slice(0, 3)"
              :key="`${entry.id}:${entry.grant_id}`"
              class="grid grid-cols-[auto_minmax(0,1fr)] gap-2 p-2"
            >
              <span
                class="mt-0.5 grid size-7 place-items-center rounded-md text-[9px] font-bold"
                :class="fileBadge(entry).tone"
                >{{ fileBadge(entry).label }}</span
              >
              <div class="grid min-w-0 gap-1">
                <p class="break-words text-sm font-semibold">
                  {{ entry.title }}
                </p>
                <p class="text-xs text-n-slate-11">
                  {{
                    [entry.document_code, entry.company || entry.unit]
                      .filter(Boolean)
                      .join(' · ')
                  }}
                </p>
                <button
                  type="button"
                  class="rounded-md border border-n-blue-7 px-2 py-1 text-xs font-semibold text-n-blue-11 hover:bg-n-blue-3"
                  @click="select(entry)"
                >
                  {{ t('read_and_acknowledge') }}
                </button>
              </div>
            </li>
          </ul>
        </section>
        <section class="rounded-xl border border-n-weak bg-n-solid-1 p-3">
          <h2 class="flex items-center gap-2 pb-2 font-semibold">
            <span
              class="i-lucide-zap size-5 text-n-blue-11"
              aria-hidden="true"
            />
            {{ t('quick_access') }}
          </h2>
          <div class="grid divide-y divide-n-weak">
            <button
              type="button"
              class="flex items-center gap-2 py-2 text-left text-sm hover:text-n-blue-11"
              @click="changeView('my_pendings')"
            >
              <span
                class="i-lucide-book-open size-4 text-n-blue-11"
                aria-hidden="true"
              />{{ t('my_pendings') }}
              <span
                class="i-lucide-chevron-right ml-auto size-4"
                aria-hidden="true"
              />
            </button>
            <button
              type="button"
              class="flex items-center gap-2 py-2 text-left text-sm hover:text-n-blue-11"
              @click="changeView('history')"
            >
              <span
                class="i-lucide-history size-4 text-n-blue-11"
                aria-hidden="true"
              />{{ t('history') }}
              <span
                class="i-lucide-chevron-right ml-auto size-4"
                aria-hidden="true"
              />
            </button>
            <button
              type="button"
              class="flex items-center gap-2 py-2 text-left text-sm hover:text-n-blue-11"
              @click="showRecent"
            >
              <span
                class="i-lucide-refresh-cw size-4 text-n-blue-11"
                aria-hidden="true"
              />{{ t('updated_this_month') }}
              <span
                class="i-lucide-chevron-right ml-auto size-4"
                aria-hidden="true"
              />
            </button>
          </div>
        </section>
      </aside>
    </div>
    <p
      v-if="!history"
      class="flex items-center gap-2 rounded-lg border border-n-blue-6 bg-n-blue-2 px-3 py-2.5 text-xs font-medium text-n-blue-11"
    >
      <span class="i-lucide-info size-4 shrink-0" aria-hidden="true" />{{
        t('published_only')
      }}
    </p>
  </section>
</template>
