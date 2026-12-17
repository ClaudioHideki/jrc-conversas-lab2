<script setup>
import { computed, ref, shallowRef, watch } from 'vue';
import { useCultureTranslations } from './translations';
import { filePath, request } from './client';

const props = defineProps({
  base: { type: String, required: true },
  setup: { type: Object, required: true },
  startOpen: Boolean,
});
const emit = defineEmits(['changed', 'expired', 'cancel', 'busyChange']);
const { t } = useCultureTranslations();
const busy = ref(false);
const feedback = ref('');
const error = ref(false);
const mode = ref('files');
const uploads = ref([]);
const writing = ref('');
const manualId = ref('');
const preview = shallowRef(null);
const operatingCompany = ref('');
const companyOptions = computed(() => [
  ...new Set(props.setup.units.map(unit => unit.company)),
]);
const selectedVersion = computed(() =>
  props.setup.versions.find(
    version => version.manual_id === Number(manualId.value)
  )
);
function documentFields(version) {
  const [onlyUnit] = props.setup.units;
  const defaultUnits =
    props.setup.units.length === 1 ? [String(onlyUnit.id)] : [];
  return {
    title: version?.title ?? '',
    documentCode: version?.document_code ?? '',
    category: version?.category ?? 'manual',
    department: version?.department ?? '',
    description: version?.description ?? '',
    reviewOn: version?.review_on ?? '',
    ownerName: version?.owner_name ?? '',
    tags: version?.tags ?? '',
    evidenceMode: version?.evidence_mode || 'signature',
    readingDays: version?.reading_days ?? '',
    unitIds: version ? version.unit_ids.map(String) : defaultUnits,
  };
}

const fields = ref(documentFields());
watch(manualId, () => {
  operatingCompany.value = '';
  fields.value = documentFields(selectedVersion.value);
});

const visibleUnits = computed(() =>
  props.setup.units.filter(
    unit =>
      !operatingCompany.value ||
      unit.company === operatingCompany.value ||
      fields.value.unitIds.includes(String(unit.id))
  )
);
const formats = ['pdf', 'pptx', 'docx', 'xlsx', 'mp4'];
const format = file => file.name.split('.').at(-1).toLowerCase();
const actions = {
  draft: ['publish', 'withdraw'],
  published: ['deactivate', 'withdraw'],
  inactive: ['publish', 'withdraw'],
  withdrawn: [],
};
const manualOptions = computed(() => {
  const byManual = new Map();
  props.setup.versions
    .filter(version => version.manageable)
    .forEach(version => {
      if (!byManual.has(version.manual_id))
        byManual.set(version.manual_id, version.title);
    });
  return [...byManual.entries()];
});
const input =
  'min-w-0 rounded-lg border border-n-weak bg-n-solid-1 px-2.5 py-1.5';
const button =
  'rounded-lg border border-n-weak px-3 py-2 text-sm font-medium hover:bg-n-solid-3 disabled:opacity-50';

function clearForm() {
  operatingCompany.value = '';
  fields.value = documentFields();
  uploads.value = [];
  writing.value = '';
  manualId.value = '';
  mode.value = 'files';
  error.value = false;
  feedback.value = '';
}

async function submit(path, body, form) {
  if (busy.value) return;
  busy.value = true;
  emit('busyChange', true);
  error.value = false;
  feedback.value = '';
  try {
    await request(path, { method: 'POST', body });
    if (form) clearForm();
    else feedback.value = 'saved';
    emit('changed');
    if (form) emit('cancel');
  } catch (failure) {
    if (failure.status === 401) emit('expired');
    else {
      error.value = true;
      feedback.value =
        form && failure.status === 422 ? 'file_unavailable' : 'error';
    }
  } finally {
    busy.value = false;
    emit('busyChange', false);
  }
}

function cancelForm() {
  clearForm();
  emit('cancel');
}

function createVersion(event) {
  const form = event.currentTarget;
  const body = new FormData(form);
  body.delete('unit_ids[]');
  fields.value.unitIds.forEach(id => body.append('unit_ids[]', id));
  if (!body.getAll('unit_ids[]').length) {
    error.value = true;
    feedback.value = 'select_audience';
    return;
  }
  if (!uploads.value.length && !writing.value.trim()) {
    error.value = true;
    feedback.value = 'at_least_one_file';
    return;
  }
  uploads.value.forEach(file => body.append(`${format(file)}_files[]`, file));
  body.set('content', writing.value.trim());
  if (event.submitter?.value === 'publish') body.set('publish', 'true');
  submit(`${props.base}/admin/versions`, body, form);
}

function addFiles(fileList) {
  const chosen = Array.from(fileList);
  if (chosen.some(file => !formats.includes(format(file)))) {
    error.value = true;
    feedback.value = 'invalid_format';
    return;
  }
  const unique = new Map(
    [...uploads.value, ...chosen].map(file => [
      `${file.name}:${file.size}:${file.lastModified}`,
      file,
    ])
  );
  uploads.value = [...unique.values()];
  error.value = false;
  feedback.value = '';
}

function transition(id, action) {
  submit(`${props.base}/admin/versions/${id}/transition`, {
    transition: action,
  });
}

async function toggleContent(id) {
  if (preview.value?.id === id) {
    preview.value = null;
    return;
  }
  const selection = { id, loading: true };
  preview.value = selection;
  try {
    const result = await request(`${props.base}/admin/versions/${id}/content`);
    if (preview.value === selection)
      preview.value = { id, content: result.content };
  } catch (failure) {
    if (failure.status === 401) emit('expired');
    if (preview.value === selection) preview.value = { id, error: true };
  }
}
</script>

<template>
  <div class="grid gap-4">
    <form v-if="startOpen" class="grid gap-4" @submit.prevent="createVersion">
      <header class="flex flex-wrap items-center justify-between gap-2">
        <div class="flex items-center gap-3">
          <span
            class="grid size-11 shrink-0 place-items-center rounded-lg bg-blue-700 text-white"
          >
            <span class="i-lucide-file-plus-2 size-5" aria-hidden="true" />
          </span>
          <div>
            <h1 class="text-2xl font-bold leading-tight">
              {{ t(manualId ? 'new_version' : 'new_document') }}
            </h1>
            <p class="text-sm text-n-slate-11">
              {{ t('new_document_subtitle') }}
            </p>
          </div>
        </div>
        <button
          type="button"
          :class="button"
          :disabled="busy"
          @click="cancelForm"
        >
          {{ t('cancel') }}
        </button>
      </header>
      <div
        class="grid items-start gap-3 lg:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]"
      >
        <div class="grid min-w-0 gap-3">
          <section
            class="grid gap-x-3 gap-y-2 rounded-xl border border-n-weak bg-n-solid-1 p-3.5 sm:grid-cols-2"
          >
            <h2 class="flex items-center gap-2 font-semibold sm:col-span-2">
              <span
                class="i-lucide-info size-5 text-n-blue-11"
                aria-hidden="true"
              />
              {{ t('document_details') }}
            </h2>
            <label class="grid gap-1 text-sm sm:col-span-2">
              {{ t('title_field') }}
              <input
                name="title"
                v-model="fields.title"
                maxlength="150"
                :class="input"
                required
              />
            </label>
            <label class="grid gap-1 text-sm">
              {{ t('document_code') }}
              <input
                name="document_code"
                v-model="fields.documentCode"
                maxlength="50"
                :class="input"
              />
            </label>
            <label class="grid gap-1 text-sm">
              {{ t('category') }}
              <select name="category" v-model="fields.category" :class="input">
                <option
                  v-for="type in ['manual', 'procedure', 'policy', 'template']"
                  :key="type"
                  :value="type"
                >
                  {{ t(`categories.${type}`) }}
                </option>
              </select>
            </label>
            <label class="grid gap-1 text-sm">
              {{ t('company') }}
              <select v-model="operatingCompany" :class="input">
                <option value="">{{ t('all_companies') }}</option>
                <option v-for="company in companyOptions" :key="company">
                  {{ company }}
                </option>
              </select>
            </label>
            <label class="grid gap-1 text-sm">
              {{ t('department') }}
              <input
                name="department"
                v-model="fields.department"
                maxlength="100"
                :class="input"
              />
            </label>
            <label class="grid gap-1 text-sm sm:col-span-2">
              {{ t('content_owner') }}
              <input
                v-model="fields.ownerName"
                name="owner_name"
                maxlength="120"
                :class="input"
              />
            </label>
            <label class="grid gap-1 text-sm sm:col-span-2">
              {{ t('description') }}
              <textarea
                name="description"
                v-model="fields.description"
                rows="2"
                maxlength="4000"
                :class="input"
              />
            </label>
            <label class="grid gap-1 text-sm sm:col-span-2">
              {{ t('tags') }}
              <input
                v-model="fields.tags"
                name="tags"
                maxlength="250"
                :placeholder="t('tag_hint')"
                :class="input"
              />
            </label>
          </section>
          <section
            class="grid min-w-0 gap-2 rounded-xl border border-n-weak bg-n-solid-1 p-3.5"
          >
            <h2 class="flex items-center gap-2 font-semibold">
              <span
                class="i-lucide-file-text size-5 text-n-blue-11"
                aria-hidden="true"
              />
              {{ t('document_content') }}
            </h2>
            <div
              class="grid grid-cols-2 gap-1 rounded-lg border border-n-weak p-0.5"
            >
              <button
                type="button"
                :class="[
                  button,
                  mode === 'files' &&
                    'border-transparent bg-blue-700 text-white hover:bg-blue-700',
                ]"
                :aria-pressed="mode === 'files'"
                @click="mode = 'files'"
              >
                <span
                  class="i-lucide-upload mr-1 inline-block size-4 align-middle"
                  aria-hidden="true"
                />
                {{ t('upload_content') }}
              </button>
              <button
                type="button"
                :class="[
                  button,
                  mode === 'text' &&
                    'border-transparent bg-blue-700 text-white hover:bg-blue-700',
                ]"
                :aria-pressed="mode === 'text'"
                @click="mode = 'text'"
              >
                <span
                  class="i-lucide-pencil-line mr-1 inline-block size-4 align-middle"
                  aria-hidden="true"
                />
                {{ t('write_content') }}
              </button>
            </div>
            <label
              v-if="mode === 'files'"
              class="grid cursor-pointer justify-items-center gap-1 rounded-lg border border-dashed border-n-blue-7 bg-n-blue-2 p-3 text-center text-sm focus-within:ring-2 focus-within:ring-n-blue-9"
              @dragover.prevent
              @drop.prevent="addFiles($event.dataTransfer.files)"
            >
              <span
                class="i-lucide-upload size-5 text-n-blue-11"
                aria-hidden="true"
              />
              <span class="font-semibold text-n-blue-11">{{
                t('choose_files')
              }}</span>
              <input
                type="file"
                multiple
                accept=".pdf,.docx,.pptx,.xlsx,.mp4,video/mp4"
                class="sr-only"
                @change="
                  addFiles($event.target.files);
                  $event.target.value = '';
                "
              />
              <span class="text-xs text-n-slate-11">{{
                t('supported_files')
              }}</span>
            </label>
            <textarea
              v-else
              v-model="writing"
              maxlength="50000"
              rows="7"
              :class="input"
              :aria-label="t('write_content')"
            />
            <ul v-if="uploads.length" class="divide-y divide-n-weak text-sm">
              <li
                v-for="(file, index) in uploads"
                :key="file.name + file.size + file.lastModified"
                class="flex items-center justify-between gap-2 py-1"
              >
                <span class="break-all">{{ file.name }}</span>
                <button
                  type="button"
                  :aria-label="t('remove_file', { name: file.name })"
                  :class="button"
                  @click="uploads.splice(index, 1)"
                >
                  <span
                    class="i-lucide-trash-2 block size-4"
                    aria-hidden="true"
                  />
                </button>
              </li>
            </ul>
          </section>
        </div>
        <div class="grid min-w-0 gap-3">
          <section
            class="grid gap-2 rounded-xl border border-n-weak bg-n-solid-1 p-3.5"
          >
            <h2 class="flex items-center gap-2 font-semibold">
              <span
                class="i-lucide-calendar-days size-5 text-n-blue-11"
                aria-hidden="true"
              />
              {{ t('version_and_review') }}
            </h2>
            <label
              class="grid items-center gap-1 text-sm sm:grid-cols-[minmax(0,1fr)_minmax(0,1.9fr)]"
            >
              {{ t('publication') }}
              <select v-model="manualId" name="manual_id" :class="input">
                <option value="">{{ t('new_manual') }}</option>
                <option
                  v-for="[id, title] in manualOptions"
                  :key="id"
                  :value="id"
                >
                  {{ title }}
                </option>
              </select>
            </label>
            <div
              class="grid items-center gap-1 text-sm sm:grid-cols-[minmax(0,1fr)_minmax(0,1.9fr)]"
            >
              <span>{{ t('version') }}</span>
              <span
                class="rounded-lg border border-n-weak bg-n-solid-2 px-2.5 py-1.5"
                >{{ t('auto_version') }}</span
              >
            </div>
            <div
              class="grid items-center gap-1 text-sm sm:grid-cols-[minmax(0,1fr)_minmax(0,1.9fr)]"
            >
              <span>{{ t('publication_start') }}</span>
              <span
                class="rounded-lg border border-n-weak bg-n-solid-2 px-2.5 py-1.5"
                >{{ t('on_publication') }}</span
              >
            </div>
            <label
              class="grid items-center gap-1 text-sm sm:grid-cols-[minmax(0,1fr)_minmax(0,1.9fr)]"
            >
              {{ t('review_on') }}
              <input
                v-model="fields.reviewOn"
                name="review_on"
                type="date"
                :class="input"
              />
            </label>
          </section>
          <section
            class="grid gap-3 rounded-xl border border-n-weak bg-n-solid-1 p-3.5"
          >
            <h2 class="flex items-center gap-2 font-semibold">
              <span
                class="i-lucide-users size-5 text-n-blue-11"
                aria-hidden="true"
              />
              {{ t('audience_and_acknowledgment') }}
            </h2>
            <fieldset
              class="grid gap-1 rounded-lg border border-n-weak p-2 text-sm"
            >
              <legend class="px-1">{{ t('visibility') }}</legend>
              <label
                v-for="unit in visibleUnits"
                :key="unit.id"
                class="flex items-start gap-2 p-1"
              >
                <input
                  v-model="fields.unitIds"
                  type="checkbox"
                  name="unit_ids[]"
                  :value="String(unit.id)"
                />
                <span>{{ unit.company }} · {{ unit.name }}</span>
              </label>
            </fieldset>
            <div
              class="flex items-start gap-2 rounded-lg bg-n-blue-2 p-2.5 text-sm text-n-blue-11"
            >
              <span
                class="i-lucide-circle-check mt-0.5 size-5 shrink-0"
                aria-hidden="true"
              />
              <div>
                <p class="font-semibold">{{ t('read_acknowledgment') }}</p>
                <p class="text-xs">{{ t('mandatory_acknowledgment') }}</p>
              </div>
            </div>
            <label class="grid gap-1 text-sm">
              {{ t('evidence_mode') }}
              <select
                v-model="fields.evidenceMode"
                name="evidence_mode"
                class="rounded-lg border border-n-weak bg-n-solid-1 px-3 py-2"
              >
                <option value="signature">{{ t('evidence_signature') }}</option>
                <option value="photo">{{ t('evidence_photo') }}</option>
                <option value="both">{{ t('evidence_both') }}</option>
              </select>
            </label>
            <label
              class="grid items-center gap-1 text-sm sm:grid-cols-[minmax(0,1fr)_minmax(0,1.9fr)]"
            >
              {{ t('reading_deadline') }}
              <select
                v-model="fields.readingDays"
                name="reading_days"
                :class="input"
              >
                <option value="">{{ t('without_deadline') }}</option>
                <option
                  v-for="days in [3, 7, 15, 30]"
                  :key="days"
                  :value="days"
                >
                  {{ t('days_after_publication', { days }) }}
                </option>
              </select>
            </label>
          </section>
        </div>
      </div>
      <div
        class="sticky -bottom-4 flex flex-wrap items-center justify-end gap-2 border-t border-n-weak bg-n-solid-1 py-3 sm:-bottom-5"
      >
        <p v-if="feedback" role="alert" class="mr-auto text-sm text-n-ruby-11">
          {{ t(feedback) }}
        </p>
        <button type="submit" value="draft" :class="button" :disabled="busy">
          {{ t(busy ? 'busy' : 'create_draft') }}
        </button>
        <button
          type="submit"
          value="publish"
          class="rounded-lg bg-blue-700 px-4 py-2 text-sm font-semibold text-white disabled:opacity-50"
          :disabled="busy"
        >
          {{ t('publish') }}
        </button>
      </div>
    </form>

    <p
      v-if="!startOpen && feedback"
      :class="error ? 'text-n-ruby-11' : 'text-n-teal-11'"
      :role="error ? 'alert' : 'status'"
    >
      {{ t(feedback) }}
    </p>
    <p
      v-if="!startOpen && !setup.versions.length"
      class="rounded-xl border border-n-weak bg-n-solid-1 p-4 text-n-slate-11"
    >
      {{ t('empty') }}
    </p>
    <article
      v-for="item in startOpen ? [] : setup.versions"
      :key="item.id"
      class="grid gap-3 rounded-xl border border-n-weak bg-n-solid-1 p-4"
    >
      <div class="flex flex-wrap items-center justify-between gap-2">
        <h3 class="break-words font-semibold">
          {{ item.title }} · {{ t('published', { number: item.number }) }}
        </h3>
        <span class="rounded-full bg-n-solid-3 px-2 py-1 text-xs">{{
          t(`version_states.${item.state}`)
        }}</span>
      </div>
      <p v-if="item.description" class="break-words text-sm text-n-slate-11">
        {{ item.description }}
      </p>
      <p class="text-sm text-n-slate-11">
        {{
          setup.units
            .filter(unit => item.unit_ids.includes(unit.id))
            .map(unit => unit.name)
            .join(' · ')
        }}
      </p>
      <div class="flex flex-wrap gap-2">
        <button
          v-if="item.has_content"
          type="button"
          :class="button"
          :aria-expanded="preview?.id === item.id"
          @click="toggleContent(item.id)"
        >
          {{ t('read') }}
        </button>
        <a
          v-for="file in item.files"
          :key="file.id ?? file.kind"
          :class="button"
          :href="
            filePath(`${base}/admin`, item.id, file.kind, { assetId: file.id })
          "
          >{{ file.filename || t(file.kind) }}</a
        >
        <template v-if="item.manageable">
          <button
            v-for="action in actions[item.state]"
            :key="action"
            :class="button"
            :disabled="busy"
            @click="transition(item.id, action)"
          >
            {{ t(action) }}
          </button>
        </template>
      </div>
      <div
        v-if="preview?.id === item.id"
        class="rounded-lg bg-n-solid-2 p-3 text-sm"
      >
        <p v-if="preview.loading" role="status">{{ t('loading') }}</p>
        <p v-else-if="preview.error" role="alert">{{ t('document_error') }}</p>
        <p v-else class="whitespace-pre-wrap break-words">
          {{ preview.content }}
        </p>
      </div>
    </article>
  </div>
</template>
