<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  draftId: { type: [String, Number], required: true },
  revision: { type: Number, required: true },
});
const emit = defineEmits(['denied']);
const { t } = useI18n();
const label = (key, args = {}) =>
  t(`JRC_CONTACT_CENTER.LOCAL_IVR.BRD_${key}`, args);
const result = ref(null);
const loading = ref(false);
const failed = ref(false);
const readInventory = ref(false);
const digits = ref('');
let generation = 0;
watch(
  () => [props.accountId, props.draftId, props.revision],
  (_, previous, cleanup) => {
    digits.value = '';
    result.value = null;
    failed.value = false;
    loading.value = false;
    cleanup(() => {
      generation += 1;
    });
  },
  { immediate: true, flush: 'sync' }
);
const check = async (inventory, rehearse = false) => {
  if (loading.value) return;
  const version = generation;
  loading.value = true;
  result.value = null;
  failed.value = false;
  readInventory.value = inventory;
  try {
    const { data } = await API.brdPlan(
      props.accountId,
      props.draftId,
      props.revision,
      inventory,
      ...(rehearse ? [digits.value] : [])
    );
    if (version !== generation) return;
    if (data.revision !== props.revision || !data.plan?.nodes) {
      failed.value = true;
      return;
    }
    result.value = data;
  } catch (error) {
    if (version !== generation) return;
    if ([401, 403, 404].includes(error.response?.status)) emit('denied');
    else failed.value = true;
  } finally {
    if (version === generation) loading.value = false;
  }
};
</script>

<template>
  <section class="space-y-4 rounded-xl border border-n-blue-6 bg-n-blue-2 p-4">
    <p class="text-sm text-n-blue-11">{{ label('NOTICE', { revision }) }}</p>
    <div class="flex flex-wrap gap-2">
      <button
        type="button"
        class="rounded-lg bg-n-blue-9 px-4 py-2 text-white"
        :disabled="loading"
        @click="check(false)"
      >
        {{ label('CHECK') }}
      </button>
      <button
        type="button"
        class="rounded-lg border border-n-blue-7 bg-n-solid-1 px-4 py-2 text-n-blue-11"
        :disabled="loading"
        @click="check(true)"
      >
        {{ label('READ') }}
      </button>
    </div>
    <div class="space-y-2 rounded-lg border border-n-blue-6 bg-n-solid-1 p-4">
      <label class="block">
        {{ label('DIGITS') }}
        <input
          v-model="digits"
          type="text"
          autocomplete="off"
          maxlength="128"
          :disabled="loading"
          @input="result = null"
        />
      </label>
      <p class="text-sm">{{ label('HINT') }}</p>
      <button
        type="button"
        class="rounded-lg bg-n-blue-9 px-4 py-2 text-white disabled:opacity-50"
        :disabled="loading || !/^[0-9*#]*$/.test(digits)"
        @click="check(true, true)"
      >
        {{ label('REHEARSE') }}
      </button>
      <div v-if="result?.rehearsal" role="status">
        <p>
          {{ result.rehearsal.trace.map(step => step.node_id).join(' → ') }}
        </p>
        <p v-if="result.rehearsal.queue_id">
          {{ label('QUEUE', { id: result.rehearsal.queue_id }) }}
        </p>
        <strong>{{
          label(
            'ROUTING.' + (result.rehearsal.dispatch || result.rehearsal.outcome)
          )
        }}</strong>
        <p v-if="result.rehearsal.destination">
          {{ result.rehearsal.destination.name }} ·
          {{ result.rehearsal.destination.id }}
        </p>
      </div>
    </div>
    <p v-if="loading" role="status">{{ label('LOADING') }}</p>
    <p v-if="failed" role="alert">{{ label('ERROR') }}</p>
    <template v-if="result">
      <div v-if="readInventory" role="status">
        <template v-if="result.inventory.status === 'ok'">
          <strong>{{
            label('QUEUES', { count: result.inventory.queues.length })
          }}</strong>
          <p v-for="q in result.inventory.queues" :key="q.id">
            {{ q.name }} · {{ q.id }}
          </p>
        </template>
        <p v-else>{{ label('STATUS.' + result.inventory.status) }}</p>
      </div>
      <div class="grid gap-3 md:grid-cols-2">
        <article
          v-for="node in result.plan.nodes"
          :key="node.id"
          class="min-w-0 space-y-2 break-words rounded-lg border border-n-weak bg-n-solid-1 p-4 text-sm text-n-slate-12"
        >
          <strong>{{ label('TYPE.' + node.type) }} · {{ node.id }}</strong>
          <span
            v-if="node.id === result.plan.start"
            class="ml-2 text-n-blue-11"
            >{{ label('START') }}</span
          >
          <p v-if="node.queue_id">
            {{ label('QUEUE', { id: node.queue_id }) }}
          </p>
          <p v-for="route in node.routes" :key="route.event || route.digit">
            {{
              label('ROUTE', {
                input: route.event
                  ? label('EVENT.' + route.event)
                  : route.digit,
                target: route.target,
              })
            }}
          </p>
          <ul class="list-disc pl-4 text-n-amber-11">
            <li v-for="issue in node.issues" :key="issue">
              {{ label('ISSUE.' + issue) }}
            </li>
          </ul>
        </article>
      </div>
    </template>
  </section>
</template>
