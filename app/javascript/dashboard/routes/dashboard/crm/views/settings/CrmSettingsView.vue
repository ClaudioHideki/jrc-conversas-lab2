<script setup>
import { computed, reactive, ref, watch } from 'vue';
import { useStore } from 'vuex';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { pipelinesAPI, stagesAPI, lostReasonsAPI } from 'dashboard/api/crm';
import { crmControlClasses } from '../../crmControlClasses';
import OrganizationalStructureSettings from './OrganizationalStructureSettings.vue';

const { t } = useI18n();
const store = useStore();
const route = useRoute();
const router = useRouter();
const sections = ['structure', 'pipelines', 'reasons', 'general'];
const tab = computed(() =>
  sections.includes(route.query?.section) ? route.query.section : 'structure'
);
const selectSection = section =>
  router.replace({
    query: {
      ...route.query,
      section: section === 'structure' ? undefined : section,
    },
  });
const pipelines = ref([]);
const stages = ref([]);
const reasons = ref([]);
const selectedPipeline = ref(null);
const currentPipeline = computed(() =>
  pipelines.value.find(
    item => String(item.id) === String(selectedPipeline.value)
  )
);
const outcomes = computed(() =>
  stages.value.filter(stage => stage.is_won || stage.is_lost)
);
const stageTone = stage => {
  if (stage.is_lost) return 'bg-n-ruby-3 text-n-ruby-11';
  if (stage.is_won || stage.probability >= 70)
    return 'bg-n-teal-3 text-n-teal-11';
  if (stage.probability >= 50) return 'bg-n-amber-3 text-n-amber-11';
  if (stage.probability >= 30) return 'bg-n-iris-3 text-n-iris-11';
  return 'bg-n-blue-3 text-n-blue-11';
};
const stageLoading = ref(false);
let stageRequest = 0;
const loading = ref(false);
const saving = ref(false);
const error = ref('');
const notice = ref('');
const editor = ref(null);
const form = reactive({});
const isAdmin = computed(
  () => store.getters.getCurrentRole === 'administrator'
);
const account = computed(
  () =>
    store.getters['accounts/getAccount'](Number(route.params.accountId)) || {}
);
const apiFor = kind =>
  ({ pipeline: pipelinesAPI, stage: stagesAPI, reason: lostReasonsAPI })[kind];
const errorMessage = e =>
  []
    .concat(
      e.response?.data?.errors ||
        e.response?.data?.error ||
        t('CRM.HOMOLOGATION.SAVE_ERROR')
    )
    .join(', ');
const loadStages = async id => {
  stageRequest += 1;
  const request = stageRequest;
  selectedPipeline.value = id || null;
  stages.value = [];
  stageLoading.value = Boolean(id);
  if (!id) return;
  try {
    const { data } = await stagesAPI.list({ pipeline_id: id });
    if (request === stageRequest) stages.value = data;
  } catch (failure) {
    if (request === stageRequest) throw failure;
  } finally {
    if (request === stageRequest) stageLoading.value = false;
  }
};
const selectPipeline = async id => {
  error.value = '';
  try {
    await loadStages(id);
  } catch (e) {
    error.value = errorMessage(e);
  }
};
const load = async () => {
  loading.value = true;
  error.value = '';
  try {
    const [pipelineResponse, reasonResponse] = await Promise.all([
      pipelinesAPI.list(),
      lostReasonsAPI.list(),
    ]);
    pipelines.value = pipelineResponse.data;
    reasons.value = reasonResponse.data;
    await loadStages(
      currentPipeline.value ? currentPipeline.value.id : pipelines.value[0]?.id
    );
  } catch (e) {
    error.value = errorMessage(e);
  } finally {
    loading.value = false;
  }
};
const openEditor = (kind, record) => {
  error.value = '';
  notice.value = '';
  editor.value = { kind, id: record?.id };
  Object.keys(form).forEach(key => delete form[key]);
  Object.assign(form, { name: record?.name || '' });
  if (kind !== 'reason')
    Object.assign(form, {
      key: record?.key || '',
      position:
        record?.position ||
        (kind === 'pipeline' ? pipelines.value : stages.value).reduce(
          (max, item) => Math.max(max, item.position),
          0
        ) + 1,
      active: record?.active ?? true,
    });
  if (kind === 'stage')
    Object.assign(form, {
      pipeline_id: selectedPipeline.value,
      probability: record?.probability || 0,
      is_terminal: record?.is_terminal || false,
      is_won: record?.is_won || false,
      is_lost: record?.is_lost || false,
    });
};
const save = async () => {
  saving.value = true;
  error.value = '';
  try {
    const { kind, id } = editor.value;
    const payload = { [kind === 'reason' ? 'lost_reason' : kind]: { ...form } };
    const response = id
      ? await apiFor(kind).update(id, payload)
      : await apiFor(kind).create(payload);
    if (kind === 'pipeline') selectedPipeline.value = response.data.id;
    editor.value = null;
    await load();
    notice.value = t('CRM.HOMOLOGATION.SAVED');
  } catch (e) {
    error.value = errorMessage(e);
  } finally {
    saving.value = false;
  }
};
const remove = async (kind, record) => {
  if (
    !window.confirm(t('CRM.HOMOLOGATION.DELETE_CONFIRM', { name: record.name }))
  )
    return;
  saving.value = true;
  error.value = '';
  try {
    await apiFor(kind).delete(record.id);
    await load();
    notice.value = t('CRM.HOMOLOGATION.DELETED');
  } catch (e) {
    error.value = errorMessage(e);
  } finally {
    saving.value = false;
  }
};
watch(
  tab,
  value => {
    if (value !== 'structure' && !pipelines.value.length && !loading.value)
      load();
  },
  { immediate: true }
);
</script>

<template>
  <div class="h-full overflow-auto bg-n-background p-4 sm:p-6">
    <header class="mb-5 flex flex-wrap items-center justify-between gap-3">
      <h2 class="text-2xl font-bold text-n-slate-12">
        {{ t('CRM.HOMOLOGATION.SETTINGS_TITLE') }}
      </h2>
      <button
        v-if="tab !== 'structure'"
        class="rounded-xl border border-n-weak bg-n-solid-2 px-4 py-2 text-sm text-n-slate-12"
        :disabled="loading"
        @click="load"
      >
        {{ t('CRM.HOMOLOGATION.REFRESH') }}
      </button>
    </header>
    <p
      v-if="!isAdmin"
      class="mb-4 rounded-xl border border-amber-300 bg-amber-50 p-3 text-sm text-amber-900"
    >
      {{ t('CRM.HOMOLOGATION.ADMIN_REQUIRED') }}
    </p>
    <p
      v-if="error && !editor"
      role="alert"
      class="mb-4 rounded-xl border border-red-300 bg-red-50 p-3 text-sm text-red-800"
    >
      {{ error }}
    </p>
    <p
      v-if="notice"
      role="status"
      class="mb-4 rounded-xl border border-emerald-300 bg-emerald-50 p-3 text-sm text-emerald-800"
    >
      {{ notice }}
    </p>
    <nav class="mb-5 flex flex-wrap gap-2" role="tablist">
      <button
        v-for="key in sections"
        :key="key"
        role="tab"
        :aria-selected="tab === key"
        class="rounded-xl border px-4 py-2 text-sm font-semibold"
        :class="
          tab === key
            ? 'border-n-brand bg-n-brand text-white'
            : 'border-n-weak bg-n-solid-2 text-n-slate-11 hover:bg-n-slate-3'
        "
        @click="selectSection(key)"
      >
        {{
          key === 'pipelines'
            ? t('CRM.PIPELINE_LAYOUT.TITLE')
            : t('CRM.HOMOLOGATION.SETTINGS_TABS.' + key)
        }}
      </button>
    </nav>
    <p
      v-if="loading && tab !== 'structure'"
      role="status"
      class="p-6 text-n-slate-11"
    >
      {{ t('CRM.HOMOLOGATION.LOADING') }}
    </p>
    <OrganizationalStructureSettings v-if="tab === 'structure'" />
    <section v-else-if="tab === 'pipelines'" class="space-y-4">
      <header
        class="flex flex-wrap items-center justify-between gap-4 rounded-2xl border border-n-blue-5 bg-gradient-to-r from-n-blue-3 to-n-solid-2 p-4 sm:p-5"
      >
        <div class="flex items-center gap-3">
          <span
            class="grid size-11 shrink-0 place-items-center rounded-xl bg-n-blue-5 text-n-blue-11"
          >
            <i class="i-lucide-layers-3 size-5" aria-hidden="true" />
          </span>
          <div>
            <h3 class="text-xl font-bold text-n-slate-12">
              {{ t('CRM.PIPELINE_LAYOUT.TITLE') }}
            </h3>
            <p class="text-sm text-n-slate-11">
              {{ t('CRM.PIPELINE_LAYOUT.DESCRIPTION') }}
            </p>
          </div>
        </div>
        <button
          type="button"
          class="rounded-lg bg-n-brand px-4 py-2 text-sm font-semibold text-white"
          :disabled="!isAdmin || saving || loading"
          @click="openEditor('pipeline')"
        >
          {{ t('CRM.PIPELINE_LAYOUT.NEW_PIPELINE') }}
        </button>
      </header>
      <div
        v-if="currentPipeline"
        class="flex flex-wrap items-end gap-3 rounded-xl border border-n-weak bg-n-solid-2 p-4"
      >
        <label
          class="min-w-[min(100%,16rem)] text-xs font-semibold text-n-slate-11"
        >
          {{ t('CRM.LIST_LAYOUT.PIPELINE') }}
          <select
            :value="selectedPipeline"
            :disabled="saving || loading"
            class="mb-0 mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 p-2 text-sm"
            @change="selectPipeline($event.target.value)"
          >
            <option
              v-for="pipeline in pipelines"
              :key="pipeline.id"
              :value="pipeline.id"
            >
              {{ pipeline.name }}
            </option>
          </select>
        </label>
        <span
          class="rounded-full px-3 py-2 text-xs font-semibold"
          :class="
            currentPipeline.active
              ? 'bg-n-teal-3 text-n-teal-11'
              : 'bg-n-slate-3 text-n-slate-11'
          "
        >
          {{
            currentPipeline.active
              ? t('CRM.HOMOLOGATION.ACTIVE')
              : t('CRM.PIPELINE_LAYOUT.INACTIVE')
          }}
        </span>
        <div class="flex flex-wrap gap-2 sm:ml-auto">
          <button
            type="button"
            :disabled="!isAdmin || saving || loading"
            class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm font-semibold text-n-blue-11"
            @click="openEditor('pipeline', currentPipeline)"
          >
            {{ t('CRM.HOMOLOGATION.EDIT_PIPELINE') }}
          </button>
          <button
            type="button"
            :disabled="!isAdmin || saving || loading"
            class="rounded-lg border border-n-ruby-6 px-3 py-2 text-sm font-semibold text-n-ruby-11"
            @click="remove('pipeline', currentPipeline)"
          >
            {{ t('CRM.HOMOLOGATION.DELETE') }}
          </button>
        </div>
      </div>
      <article
        v-if="currentPipeline"
        class="min-w-0 overflow-hidden rounded-2xl border border-n-weak bg-n-solid-2 shadow-sm"
      >
        <header
          class="flex flex-wrap items-center justify-between gap-3 border-b border-n-blue-5 bg-n-blue-2 px-4 py-3"
        >
          <div class="flex items-center gap-2">
            <i
              class="i-lucide-chart-no-axes-column-increasing size-5 text-n-blue-11"
              aria-hidden="true"
            />
            <h4 class="font-bold">{{ t('CRM.PIPELINE_LAYOUT.STAGES') }}</h4>
          </div>
          <button
            type="button"
            :disabled="!isAdmin || saving || loading || stageLoading"
            class="rounded-lg bg-n-brand px-3 py-2 text-sm font-semibold text-white"
            @click="openEditor('stage')"
          >
            {{ t('CRM.HOMOLOGATION.ADD_STAGE') }}
          </button>
        </header>
        <p v-if="stageLoading" class="p-4 text-sm" role="status">
          {{ t('CRM.HOMOLOGATION.LOADING') }}
        </p>
        <div v-else-if="stages.length" class="overflow-x-auto">
          <table class="w-full min-w-[580px] text-left text-sm">
            <thead class="bg-n-blue-3 text-xs font-semibold text-n-slate-12">
              <tr>
                <th scope="col" class="px-4 py-2.5">
                  {{ t('CRM.HOMOLOGATION.POSITION') }}
                </th>
                <th scope="col" class="px-3 py-2.5">
                  {{ t('CRM.LIST_LAYOUT.STAGE') }}
                </th>
                <th scope="col" class="px-3 py-2.5">
                  {{ t('CRM.HOMOLOGATION.PROBABILITY') }}
                </th>
                <th scope="col" class="px-4 py-2.5 text-right">
                  {{ t('CRM.HOMOLOGATION.ACTIONS') }}
                </th>
              </tr>
            </thead>
            <tbody class="divide-y divide-n-weak">
              <tr
                v-for="stage in stages"
                :key="stage.id"
                class="hover:bg-n-blue-2"
              >
                <td class="px-4 py-2 tabular-nums">{{ stage.position }}</td>
                <td class="px-3 py-2">
                  <span
                    class="inline-flex rounded-lg px-2.5 py-1 font-semibold"
                    :class="stageTone(stage)"
                    >{{ stage.name }}</span
                  >
                </td>
                <td class="px-3 py-2">
                  <div class="flex items-center gap-2">
                    <progress
                      aria-hidden="true"
                      :value="stage.probability || 0"
                      max="100"
                      class="h-2 w-full min-w-16 max-w-40 overflow-hidden rounded-full bg-n-blue-4 [&::-moz-progress-bar]:bg-n-teal-9 [&::-webkit-progress-bar]:bg-n-blue-4 [&::-webkit-progress-value]:rounded-full [&::-webkit-progress-value]:bg-n-teal-9"
                    />
                    <span class="shrink-0 tabular-nums"
                      >{{ stage.probability || 0 }}%</span
                    >
                  </div>
                </td>
                <td class="px-4 py-2">
                  <div class="flex justify-end gap-2">
                    <button
                      type="button"
                      :disabled="!isAdmin || saving || loading"
                      class="rounded-lg border border-n-blue-6 px-3 py-1.5 text-sm font-semibold text-n-blue-11"
                      @click="openEditor('stage', stage)"
                    >
                      {{ t('CRM.HOMOLOGATION.EDIT') }}
                    </button>
                    <button
                      type="button"
                      :disabled="!isAdmin || saving || loading"
                      class="rounded-lg border border-n-ruby-6 px-3 py-1.5 text-sm text-n-ruby-11"
                      @click="remove('stage', stage)"
                    >
                      {{ t('CRM.HOMOLOGATION.DELETE') }}
                    </button>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
        <p v-else-if="!loading" class="p-6 text-center text-sm text-n-slate-11">
          {{ t('CRM.HOMOLOGATION.NO_STAGES') }}
        </p>
      </article>
      <div
        v-if="outcomes.length"
        class="flex flex-wrap items-center gap-2 rounded-xl border border-n-weak bg-n-solid-2 p-3"
      >
        <h4 class="mr-3 flex items-center gap-2 font-bold">
          <i
            class="i-lucide-target size-4 text-n-blue-11"
            aria-hidden="true"
          />{{ t('CRM.PIPELINE_LAYOUT.OUTCOMES') }}
        </h4>
        <span
          v-for="stage in outcomes"
          :key="stage.id"
          class="rounded-lg px-3 py-1.5 text-sm font-semibold"
          :class="stageTone(stage)"
          >{{ stage.name }} · {{ stage.probability || 0 }}%</span
        >
      </div>
    </section>
    <section
      v-else-if="tab === 'reasons'"
      class="rounded-xl border border-n-weak bg-n-solid-2 p-4"
    >
      <button
        :disabled="!isAdmin || saving"
        class="mb-4 rounded-lg bg-n-brand px-4 py-2 text-sm text-white"
        @click="openEditor('reason')"
      >
        {{ t('CRM.HOMOLOGATION.ADD_REASON') }}
      </button>
      <div
        v-for="reason in reasons"
        :key="reason.id"
        class="flex flex-wrap items-center justify-between gap-3 border-t border-n-weak py-3"
      >
        <span>{{ reason.name }}</span>
        <div class="flex gap-2">
          <button
            :disabled="!isAdmin || saving"
            class="rounded-lg border px-3 py-2 text-sm"
            @click="openEditor('reason', reason)"
          >
            {{ t('CRM.HOMOLOGATION.EDIT') }}</button
          ><button
            :disabled="!isAdmin || saving"
            class="rounded-lg border border-red-300 px-3 py-2 text-sm text-red-700"
            @click="remove('reason', reason)"
          >
            {{ t('CRM.HOMOLOGATION.DELETE') }}
          </button>
        </div>
      </div>
      <p v-if="!reasons.length" class="p-6 text-center text-n-slate-11">
        {{ t('CRM.HOMOLOGATION.NO_REASONS') }}
      </p>
    </section>
    <section v-else class="rounded-xl border border-n-weak bg-n-solid-2 p-5">
      <h3 class="mb-4 text-lg font-semibold">{{ account.name }}</h3>
      <dl class="grid gap-4 sm:grid-cols-2">
        <div>
          <dt class="text-sm text-n-slate-11">
            {{ t('CRM.HOMOLOGATION.LOCALE') }}
          </dt>
          <dd class="mt-1 font-semibold">{{ account.locale }}</dd>
        </div>
        <div>
          <dt class="text-sm text-n-slate-11">
            {{ t('CRM.HOMOLOGATION.TIMEZONE') }}
          </dt>
          <dd class="mt-1 font-semibold">
            {{
              account.reporting_timezone ||
              t('CRM.HOMOLOGATION.DEFAULT_TIMEZONE')
            }}
          </dd>
        </div>
      </dl>
      <p class="mt-5 text-sm text-n-slate-11">
        {{ t('CRM.HOMOLOGATION.GENERAL_SETTINGS_HELP') }}
      </p>
    </section>
    <Teleport to="body"
      ><div
        v-if="editor"
        :class="crmControlClasses"
        class="fixed inset-0 z-[80] flex items-center justify-center bg-black/40 p-4"
      >
        <form
          role="dialog"
          aria-modal="true"
          :aria-label="t('CRM.HOMOLOGATION.EDIT_SETTINGS')"
          class="max-h-[calc(100dvh-2rem)] w-full max-w-lg space-y-4 overflow-y-auto rounded-xl border border-n-weak bg-n-solid-2 p-6 shadow-2xl"
          @submit.prevent="save"
        >
          <h3 class="text-lg font-semibold">
            {{ t('CRM.HOMOLOGATION.EDIT_SETTINGS') }}
          </h3>
          <p
            v-if="error"
            role="alert"
            class="rounded-lg border border-red-300 bg-red-50 p-3 text-sm text-red-800"
          >
            {{ error }}
          </p>
          <label class="block text-sm"
            >{{ t('CRM.HOMOLOGATION.NAME')
            }}<input
              v-model="form.name"
              required
              class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 p-2"
          /></label>
          <template v-if="editor.kind !== 'reason'"
            ><label class="block text-sm"
              >{{ t('CRM.HOMOLOGATION.KEY')
              }}<input
                v-model="form.key"
                required
                pattern="[a-z0-9_-]+"
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 p-2" /></label
            ><label class="block text-sm"
              >{{ t('CRM.HOMOLOGATION.POSITION')
              }}<input
                v-model.number="form.position"
                type="number"
                min="1"
                required
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 p-2" /></label
            ><label class="flex items-center gap-2 text-sm"
              ><input v-model="form.active" type="checkbox" />{{
                t('CRM.HOMOLOGATION.ACTIVE')
              }}</label
            ></template
          >
          <template v-if="editor.kind === 'stage'"
            ><label class="block text-sm"
              >{{ t('CRM.HOMOLOGATION.PROBABILITY')
              }}<input
                v-model.number="form.probability"
                type="number"
                min="0"
                max="100"
                step="0.01"
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-2 p-2" /></label
            ><label
              v-for="key in ['is_terminal', 'is_won', 'is_lost']"
              :key="key"
              class="flex items-center gap-2 text-sm"
              ><input v-model="form[key]" type="checkbox" />{{
                t('CRM.HOMOLOGATION.STAGE_FLAGS.' + key)
              }}</label
            ></template
          >
          <div class="flex justify-end gap-2">
            <button
              type="button"
              :disabled="saving"
              class="rounded-lg border px-4 py-2 text-sm"
              @click="editor = null"
            >
              {{ t('CRM.CANCEL') }}</button
            ><button
              type="submit"
              :disabled="saving"
              class="rounded-lg bg-n-brand px-4 py-2 text-sm text-white"
            >
              {{ t('CRM.HOMOLOGATION.SAVE') }}
            </button>
          </div>
        </form>
      </div></Teleport
    >
  </div>
</template>
