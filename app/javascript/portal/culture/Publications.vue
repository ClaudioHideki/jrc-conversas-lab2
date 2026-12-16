<script setup>
import { computed, ref, shallowRef, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { filePath, request } from './client';

const props = defineProps({
  base: { type: String, required: true },
  setup: { type: Object, required: true },
  materials: Boolean,
  startOpen: Boolean,
});
const emit = defineEmits(['changed', 'expired', 'cancel']);
const { t } = useI18n();
const busy = ref(false);
const feedback = ref('');
const error = ref(false);
const showForm = ref(props.startOpen);
const mode = ref('files');
const uploads = ref([]);
const writing = ref('');
const manualId = ref('');
const preview = shallowRef(null);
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
    reviewOn: '',
    unitIds: version ? version.unit_ids.map(String) : defaultUnits,
  };
}

const fields = ref(documentFields());
watch(manualId, () => {
  fields.value = documentFields(selectedVersion.value);
});

const formats = ['pdf', 'pptx', 'docx', 'xlsx'];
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
const input = 'min-w-0 rounded-lg border border-n-weak bg-n-solid-2 px-3 py-2';
const button =
  'rounded-lg border border-n-weak px-3 py-2 text-sm font-medium hover:bg-n-solid-3 disabled:opacity-50';

async function submit(path, body, form) {
  if (busy.value) return;
  busy.value = true;
  error.value = false;
  feedback.value = '';
  try {
    await request(path, { method: 'POST', body });
    if (form) {
      fields.value = documentFields();
      uploads.value = [];
      writing.value = '';
      manualId.value = '';
      mode.value = 'files';
      showForm.value = false;
    }
    feedback.value = 'saved';
    emit('changed');
  } catch (failure) {
    if (failure.status === 401) emit('expired');
    else {
      error.value = true;
      feedback.value =
        form && failure.status === 422 ? 'file_unavailable' : 'error';
    }
  } finally {
    busy.value = false;
  }
}

function cancelForm() {
  fields.value = documentFields();
  uploads.value = [];
  writing.value = '';
  manualId.value = '';
  mode.value = 'files';
  showForm.value = false;
  error.value = false;
  feedback.value = '';
  emit('cancel');
}

function createVersion(event) {
  const form = event.currentTarget;
  const body = new FormData(form);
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
    <button
      v-if="!materials && !showForm"
      type="button"
      :class="button"
      class="justify-self-start text-n-blue-11"
      @click="showForm = true"
    >
      {{ t('new_document') }}
    </button>
    <form
      v-if="!materials && showForm"
      class="grid gap-4"
      @submit.prevent="createVersion"
    >
      <header class="flex flex-wrap items-center justify-between gap-2">
        <h3 class="text-xl font-semibold">
          {{ t(manualId ? 'new_version' : 'new_document') }}
        </h3>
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
        class="grid items-start gap-4 lg:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]"
      >
        <div class="grid min-w-0 gap-3">
          <section
            class="grid gap-3 rounded-xl border border-n-weak bg-n-solid-1 p-4 sm:grid-cols-2"
          >
            <h4 class="font-semibold sm:col-span-2">
              {{ t('document_details') }}
            </h4>
            <label class="grid gap-1 text-sm sm:col-span-2">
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
            <label class="grid gap-1 text-sm sm:col-span-2">
              {{ t('sector') }}
              <input
                name="department"
                v-model="fields.department"
                maxlength="100"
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
          </section>
          <section
            class="grid min-w-0 gap-3 rounded-xl border border-n-weak bg-n-solid-1 p-4"
          >
            <h4 class="font-semibold">{{ t('document_content') }}</h4>
            <div class="flex flex-wrap gap-2">
              <button
                type="button"
                :class="[
                  button,
                  mode === 'files' && 'bg-n-blue-3 text-n-blue-11',
                ]"
                :aria-pressed="mode === 'files'"
                @click="mode = 'files'"
              >
                {{ t('upload_content') }}
              </button>
              <button
                type="button"
                :class="[
                  button,
                  mode === 'text' && 'bg-n-blue-3 text-n-blue-11',
                ]"
                :aria-pressed="mode === 'text'"
                @click="mode = 'text'"
              >
                {{ t('write_content') }}
              </button>
            </div>
            <label
              v-if="mode === 'files'"
              class="grid cursor-pointer gap-2 rounded-lg border border-dashed border-n-blue-7 bg-n-blue-2 p-4 text-sm focus-within:ring-2 focus-within:ring-n-blue-9"
            >
              <span class="font-medium text-n-blue-11">{{
                t('choose_files')
              }}</span>
              <input
                type="file"
                multiple
                accept=".pdf,.docx,.pptx,.xlsx"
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
            class="grid gap-3 rounded-xl border border-n-weak bg-n-solid-1 p-4"
          >
            <h4 class="font-semibold">{{ t('version_and_review') }}</h4>
            <p class="text-sm text-n-slate-11">{{ t('auto_version') }}</p>
            <label class="grid gap-1 text-sm">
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
            class="grid gap-3 rounded-xl border border-n-weak bg-n-solid-1 p-4"
          >
            <h4 class="font-semibold">
              {{ t('audience_and_acknowledgment') }}
            </h4>
            <fieldset class="grid gap-2 text-sm">
              <legend>{{ t('public') }}</legend>
              <label
                v-for="unit in setup.units"
                :key="unit.id"
                class="flex items-start gap-2"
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
            <p class="rounded-lg bg-n-blue-3 p-3 text-sm text-n-blue-11">
              {{ t('mandatory_acknowledgment') }}
            </p>
          </section>
        </div>
      </div>
      <div class="flex flex-wrap justify-end gap-2">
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
      v-if="feedback"
      :class="error ? 'text-n-ruby-11' : 'text-n-teal-11'"
      :role="error ? 'alert' : 'status'"
    >
      {{ t(feedback) }}
    </p>
    <p
      v-if="!showForm && !setup.versions.length"
      class="rounded-xl border border-n-weak bg-n-solid-1 p-4 text-n-slate-11"
    >
      {{ t('empty') }}
    </p>
    <article
      v-for="item in showForm ? [] : setup.versions"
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
        <template v-if="!materials && item.manageable">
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
