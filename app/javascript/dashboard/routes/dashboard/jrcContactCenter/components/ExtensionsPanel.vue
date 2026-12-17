<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import JrcContactCenterAPI from 'dashboard/api/jrcContactCenter';
import CallHistoryPanel from '../../webphone/CallHistoryPanel.vue';
import { agentStateLabels } from '../agentStateLabels';

const props = defineProps({ accountId: { type: Number, required: true } });
const { t } = useI18n();
const states = computed(() => agentStateLabels(t));
const agents = ref([]);
const selectedId = ref(null);
const loading = ref(true);
const failed = ref(false);
const refresh = ref(0);
const selected = computed(() =>
  agents.value.find(agent => agent.id === selectedId.value)
);

watch(
  [() => props.accountId, refresh],
  ([accountId], previous, onCleanup) => {
    const controller = new AbortController();
    onCleanup(() => controller.abort());
    if (accountId !== previous?.[0]) {
      agents.value = [];
      selectedId.value = null;
    }

    const load = async () => {
      loading.value = true;
      failed.value = false;
      try {
        const { data } = await JrcContactCenterAPI.extensions(
          accountId,
          controller.signal
        );
        if (controller.signal.aborted) return;
        agents.value = data.agents;
        if (!selected.value?.history_available) selectedId.value = null;
      } catch {
        if (controller.signal.aborted) return;
        agents.value = [];
        selectedId.value = null;
        failed.value = true;
      } finally {
        if (!controller.signal.aborted) loading.value = false;
      }
    };
    load();
  },
  { immediate: true }
);

const refreshTimer = setInterval(() => {
  if (!loading.value && !document.hidden) refresh.value += 1;
}, 10000);
onBeforeUnmount(() => clearInterval(refreshTimer));

const fetchHistory = params =>
  JrcContactCenterAPI.extensionHistory(
    props.accountId,
    selectedId.value,
    params
  );
</script>

<template>
  <section class="flex flex-col gap-4 p-4">
    <header class="flex items-center justify-between gap-3">
      <h1 class="text-xl font-semibold text-n-slate-12">
        {{ t('JRC_CONTACT_CENTER.EXTENSIONS.TITLE') }}
      </h1>
      <button
        type="button"
        class="rounded-lg border border-n-weak px-3 py-2 text-sm"
        :disabled="loading"
        @click="refresh += 1"
      >
        {{ t('JRC_CONTACT_CENTER.EXTENSIONS.REFRESH') }}
      </button>
    </header>
    <p v-if="agents.length" class="text-xs text-n-slate-11">
      {{ t('JRC_CONTACT_CENTER.EXTENSIONS.REGISTRATION_UNAVAILABLE') }}
    </p>
    <p v-if="failed" role="alert" class="text-sm text-n-ruby-11">
      {{ t('JRC_CONTACT_CENTER.EXTENSIONS.ERROR') }}
    </p>
    <p v-else-if="loading && !agents.length" role="status" class="text-sm">
      {{ t('JRC_CONTACT_CENTER.EXTENSIONS.LOADING') }}
    </p>
    <p v-else-if="!agents.length" class="text-sm text-n-slate-11">
      {{ t('JRC_CONTACT_CENTER.EXTENSIONS.EMPTY') }}
    </p>
    <div v-else class="overflow-x-auto rounded-xl border border-n-weak">
      <table class="w-full text-left text-sm">
        <thead class="bg-n-alpha-1 text-n-slate-11">
          <tr>
            <th scope="col" class="p-3">
              {{ t('JRC_CONTACT_CENTER.EXTENSIONS.AGENT') }}
            </th>
            <th scope="col" class="p-3">
              {{ t('JRC_CONTACT_CENTER.EXTENSIONS.EXTENSION') }}
            </th>
            <th scope="col" class="p-3">
              {{ t('JRC_CONTACT_CENTER.EXTENSIONS.STATE') }}
            </th>
            <th scope="col" class="p-3">
              {{ t('JRC_CONTACT_CENTER.EXTENSIONS.SIP') }}
            </th>
            <th scope="col" class="p-3">
              {{ t('JRC_CONTACT_CENTER.EXTENSIONS.HISTORY') }}
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="agent in agents"
            :key="agent.id"
            class="border-t border-n-weak"
          >
            <th scope="row" class="p-3 font-medium">{{ agent.name }}</th>
            <td class="p-3">{{ agent.extension || '—' }}</td>
            <td class="p-3">
              {{
                states[agent.state] ||
                t('JRC_CONTACT_CENTER.EXTENSIONS.UNKNOWN')
              }}
            </td>
            <td class="p-3">
              {{
                t(
                  agent.sip_enabled
                    ? 'JRC_CONTACT_CENTER.EXTENSIONS.SIP_ENABLED'
                    : 'JRC_CONTACT_CENTER.EXTENSIONS.SIP_DISABLED'
                )
              }}
            </td>
            <td class="p-3">
              <button
                v-if="agent.history_available"
                type="button"
                class="rounded-lg border border-n-weak px-3 py-2 text-n-blue-11"
                :aria-pressed="selectedId === agent.id"
                @click="selectedId = agent.id"
              >
                {{ t('JRC_CONTACT_CENTER.EXTENSIONS.HISTORY') }}
              </button>
              <span v-else class="text-n-slate-11">
                {{ t('JRC_CONTACT_CENTER.EXTENSIONS.HISTORY_UNAVAILABLE') }}
              </span>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    <section
      v-if="selected"
      class="overflow-hidden rounded-xl border border-n-weak"
    >
      <header class="flex items-center justify-between gap-3 p-3">
        <h2 class="font-semibold">{{ selected.name }}</h2>
        <button
          type="button"
          class="text-sm text-n-blue-11"
          @click="selectedId = null"
        >
          {{ t('JRC_CONTACT_CENTER.EXTENSIONS.CLOSE') }}
        </button>
      </header>
      <CallHistoryPanel
        :key="`${accountId}:${selected.id}`"
        :fetch-supervised-history="fetchHistory"
      />
    </section>
  </section>
</template>
