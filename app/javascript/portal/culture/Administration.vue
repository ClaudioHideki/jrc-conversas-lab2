<script setup>
import { onMounted, ref, watch } from 'vue';
import { useCultureTranslations } from './translations';
import { request } from './client';
import Reports from './Reports.vue';
import Publications from './Publications.vue';
import Collaborators from './Collaborators.vue';
import Imports from './Imports.vue';

const props = defineProps({
  base: { type: String, required: true },
  createDocument: Boolean,
  publicationRevision: { type: Number, default: 0 },
});
const emit = defineEmits(['expired', 'changed', 'closeDocument', 'busyChange']);
const { t } = useCultureTranslations();
const section = ref('overview');
const setup = ref(null);
const error = ref('');
const sections = [
  'overview',
  'people',
  'confirmations',
  'pendings',
  'materials',
  'imports',
];

async function loadSetup() {
  error.value = '';
  try {
    setup.value = await request(`${props.base}/admin/setup`);
  } catch (failure) {
    if (failure.status === 401) emit('expired');
    else error.value = 'forbidden';
  }
}
onMounted(loadSetup);
watch(() => props.publicationRevision, loadSetup);

function refreshDocuments() {
  if (!props.createDocument) loadSetup();
  emit('changed');
}
</script>

<template>
  <section class="grid gap-4">
    <div v-if="error || !setup" class="flex items-center justify-between gap-3">
      <p v-if="error" class="text-n-ruby-11" role="alert">{{ t(error) }}</p>
      <p v-else role="status">{{ t('loading') }}</p>
      <button
        v-if="createDocument"
        type="button"
        class="rounded-lg border border-n-weak px-3 py-2 text-sm"
        @click="emit('closeDocument')"
      >
        {{ t('cancel') }}
      </button>
    </div>
    <template v-else>
      <nav
        v-if="!createDocument"
        class="flex flex-wrap gap-2"
        :aria-label="t('admin')"
      >
        <button
          v-for="item in sections"
          :key="item"
          class="rounded-lg border border-n-weak px-3 py-2 text-sm font-medium"
          :class="
            section === item ? 'bg-n-blue-3 text-n-blue-11' : 'bg-n-solid-1'
          "
          :aria-current="section === item ? 'page' : undefined"
          @click="section = item"
        >
          {{ t(item) }}
        </button>
      </nav>
      <Publications
        v-if="createDocument || section === 'materials'"
        :base="base"
        :setup="setup"
        :start-open="createDocument"
        @changed="refreshDocuments"
        @cancel="emit('closeDocument')"
        @busy-change="emit('busyChange', $event)"
        @expired="emit('expired')"
      />
      <Reports
        v-else-if="['overview', 'confirmations', 'pendings'].includes(section)"
        :key="`${section}:${publicationRevision}`"
        :base="base"
        :setup="setup"
        :section="section"
        @expired="emit('expired')"
      />
      <Collaborators
        v-else-if="section === 'people'"
        :base="base"
        :units="setup.units"
        @expired="emit('expired')"
      />
      <Imports v-else :base="base" :setup="setup" @expired="emit('expired')" />
    </template>
  </section>
</template>
