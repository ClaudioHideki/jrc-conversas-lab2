<script setup>
import { computed, nextTick, ref } from 'vue';
import PabxCatalog from './PabxCatalog.vue';
import PabxPublication from './PabxPublication.vue';
import ExtensionDialog from './ExtensionDialog.vue';
import { usePabxCatalogLabel } from './usePabxCatalogLabel';

const props = defineProps({
  accountId: { type: [Number, String], required: true },
  resource: { type: String, required: true },
  canAdminister: Boolean,
  canRegister: Boolean,
  canMonitor: Boolean,
  writable: Boolean,
});
const emit = defineEmits(['local', 'changed', 'register']);
const label = usePabxCatalogLabel();
const queues = computed(() => props.resource === 'queues');
const publication = ref(null);
const dialog = ref(null);
const mode = ref('');
const target = ref(null);
const unit = ref('');
const saving = ref(false);
const revision = ref(0);
const queueTitle = computed(() =>
  label(mode.value === 'edit' ? 'EDIT_QUEUE' : 'NEW_QUEUE')
);

async function showEditor({ row, unitId, registered } = {}) {
  if (saving.value || mode.value || !props.writable) return;
  if (row && (!unitId || !row.id)) return;
  mode.value = row ? 'edit' : 'new';
  if (queues.value)
    target.value = registered ? { local: registered } : row || null;
  else target.value = row ? { remoteId: row.id, number: row.name } : null;
  await nextTick();
  dialog.value?.showModal();
  publication.value?.openUnit(unitId || unit.value);
}
function prepareQueue(item) {
  if (queues.value && item?.id && item.unit_id)
    showEditor({ registered: item, unitId: item.unit_id });
}
defineExpose({ prepareQueue });
function close(refresh) {
  dialog.value?.close();
  mode.value = '';
  target.value = null;
  if (refresh) {
    revision.value += 1;
    emit('changed');
  }
}
</script>

<template>
  <div class="space-y-3" data-line-desk>
    <div class="flex flex-wrap items-center justify-end gap-2 text-sm">
      <button
        type="button"
        data-show-local
        :disabled="saving"
        class="mr-auto inline-flex items-center gap-2 rounded-lg border border-blue-200 bg-white px-3 py-2 font-semibold text-blue-800 dark:bg-slate-900 dark:text-blue-100"
        @click="emit('local')"
      >
        <span
          class="size-4"
          :class="queues ? 'i-lucide-users' : 'i-lucide-key-round'"
        />
        {{ label(queues ? 'MANAGE_TEAMS' : 'SIP_ACCESS') }}
      </button>
      <button
        v-if="writable"
        type="button"
        data-create-remote
        :disabled="saving || !!mode"
        class="inline-flex items-center gap-2 rounded-lg bg-blue-700 px-4 py-2 font-semibold text-white shadow-sm hover:bg-blue-800 disabled:opacity-50"
        @click="showEditor()"
      >
        <span class="i-lucide-plus size-4" />
        {{ label(queues ? 'NEW_QUEUE' : 'NEW_EXTENSION') }}
      </button>
    </div>
    <PabxCatalog
      :key="revision"
      :account-id="accountId"
      :fixed-resource="resource"
      :can-administer="canAdminister"
      :can-monitor="canMonitor"
      :editable="writable"
      unified
      @unit="unit = $event"
      @changed="emit('changed')"
      @saving="saving = $event"
      @edit="showEditor"
    />
    <dialog
      v-if="mode && queues"
      ref="dialog"
      aria-labelledby="queue-title"
      class="fixed inset-0 m-auto max-h-[92dvh] w-11/12 max-w-3xl space-y-3 overflow-y-auto rounded-2xl bg-white p-5 text-sm text-blue-950 shadow-2xl backdrop:bg-blue-950/40 dark:bg-slate-900 dark:text-white"
      @cancel.prevent="publication?.dismiss()"
    >
      <h2 id="queue-title" class="flex items-center gap-3 text-xl font-bold">
        <span class="i-lucide-layers size-6 text-blue-600" />
        {{ queueTitle }} {{ target?.name }}
      </h2>
      <p>
        {{
          label(
            target?.local && !target.id
              ? 'QUEUE_REGISTERED'
              : target
                ? 'QUEUE_EDIT_HELP'
                : 'QUEUE_CREATE_HELP'
          )
        }}
      </p>
      <PabxPublication
        ref="publication"
        :account-id="accountId"
        resource="queues"
        :queue-mode="mode"
        :queue-target="target"
        @closed="close"
      >
        <template v-if="canRegister" #register="{ unit: unitId }">
          <button
            type="button"
            class="font-semibold text-blue-700 dark:text-blue-200"
            data-register-queue
            @click="emit('register', unitId)"
          >
            {{ label('REGISTER_QUEUE') }}
          </button>
        </template>
      </PabxPublication>
    </dialog>
    <PabxPublication
      v-else-if="mode"
      ref="publication"
      :account-id="accountId"
      resource="extensions"
      @closed="close"
    >
      <template #extensions="{ flow }">
        <ExtensionDialog :flow="flow" :mode="mode" :target="target" />
      </template>
    </PabxPublication>
  </div>
</template>
