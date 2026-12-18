<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { useAccount } from 'dashboard/composables/useAccount';
import FlowsPage from './FlowsPage.vue';
import AgentFlowsPage from './AgentFlowsPage.vue';
import NativeFlowModule from './NativeFlowModule.vue';
import IvrDraftsPage from '../jrcContactCenter/views/IvrDraftsPage.vue';
import messages from './workspace.en.json';

const { t } = useI18n({
  useScope: 'local',
  messages: { en: messages, pt_BR: messages, pt: messages },
});
const store = useStore();
const { currentAccount, accountId, accountScopedRoute } = useAccount();
const enabled = computed(
  () =>
    window.chatwootConfig?.jrcFlowsEnabled === true &&
    currentAccount.value?.features?.jrc_flows === true
);
const connections = computed(
  () =>
    window.chatwootConfig?.jrcBrokerEnabled === true &&
    currentAccount.value?.features?.jrc_broker === true
);
const administrator = computed(
  () =>
    store.getters.getCurrentRole === 'administrator' &&
    !store.getters.getCurrentCustomRoleId
);
const permissions = computed(
  () =>
    store.getters.getCurrentUser?.accounts?.find(
      a => String(a.id) === String(accountId.value)
    )?.permissions || []
);
const voice = computed(
  () =>
    currentAccount.value?.features?.jrc_contact_center === true &&
    permissions.value.includes('jrc_contact_center_view') &&
    permissions.value.includes('jrc_contact_center_configure')
);
const identity = computed(() =>
  JSON.stringify([
    accountId.value,
    store.getters.getCurrentUser?.id,
    store.getters.getCurrentRole,
    store.getters.getCurrentCustomRoleId,
    permissions.value.slice().sort(),
    enabled.value,
    voice.value,
  ])
);
const areas = computed(() => [
  { id: 'broker', icon: 'i-lucide-bot' },
  ...(voice.value ? [{ id: 'voice', icon: 'i-lucide-phone-call' }] : []),
  { id: 'local', icon: 'i-lucide-workflow' },
]);
const area = ref('');
const visited = ref([]);
function open(id) {
  area.value = id;
  if (!visited.value.includes(id)) visited.value.push(id);
}
watch(
  identity,
  () => {
    visited.value = [];
    open(administrator.value ? 'broker' : 'local');
  },
  { immediate: true, flush: 'sync' }
);
</script>

<template>
  <div
    :key="identity"
    class="flex h-full min-w-0 flex-1 flex-col overflow-hidden"
  >
    <p v-if="!enabled" class="p-6 text-n-slate-11">{{ t('DISABLED') }}</p>
    <template v-else>
      <header
        class="flex flex-wrap items-center justify-between gap-3 border-b border-n-weak bg-n-solid-1 p-3"
      >
        <nav :aria-label="t('TITLE')" class="flex flex-wrap gap-1">
          <button
            v-for="item in areas"
            :key="item.id"
            type="button"
            :data-flow-area="item.id"
            :aria-pressed="area === item.id"
            class="flex items-center gap-2 rounded-lg px-3 py-2 text-sm font-medium"
            :class="
              area === item.id
                ? 'bg-n-blue-9 text-white'
                : 'text-n-slate-12 hover:bg-n-blue-2'
            "
            @click="open(item.id)"
          >
            <span :class="item.icon" aria-hidden="true" />{{
              t('AREAS.' + item.id)
            }}
          </button>
        </nav>
        <RouterLink
          v-if="connections"
          class="flex items-center gap-2 text-sm text-n-blue-11"
          :to="accountScopedRoute('jrc_broker_connections')"
        >
          <span class="i-ri-whatsapp-line size-4" />{{ t('CONNECTIONS') }}
        </RouterLink>
      </header>
      <div
        v-if="visited.includes('broker')"
        v-show="area === 'broker'"
        class="min-h-0 flex-1 overflow-auto"
      >
        <NativeFlowModule embedded />
      </div>
      <div
        v-if="voice && visited.includes('voice')"
        v-show="area === 'voice'"
        class="min-h-0 flex-1 overflow-auto"
      >
        <section
          class="mx-4 mt-4 space-y-3 rounded-xl border border-n-blue-6 bg-n-blue-2 p-4 text-sm text-n-slate-12"
        >
          <h2 class="text-base font-semibold text-n-blue-11">
            {{ t('VOICE.TITLE') }}
          </h2>
          <p>{{ t('VOICE.LIMIT') }}</p>
          <div class="flex flex-wrap gap-3 font-medium text-n-blue-11">
            <RouterLink
              :to="accountScopedRoute('jrc_contact_center_control_desk')"
              >{{ t('VOICE.DESK') }}</RouterLink
            >
            <RouterLink
              :to="
                accountScopedRoute('jrc_contact_center_admin_section', {
                  section: 'queues',
                })
              "
              >{{ t('VOICE.QUEUES') }}</RouterLink
            >
            <RouterLink
              :to="accountScopedRoute('jrc_contact_center_pabx_configuration')"
              >{{ t('VOICE.PABX') }}</RouterLink
            >
            <RouterLink
              v-if="
                administrator &&
                store.getters.getCurrentUser?.type === 'SuperAdmin'
              "
              :to="accountScopedRoute('ramal_settings')"
              >{{ t('VOICE.SETUP') }}</RouterLink
            >
            <RouterLink :to="accountScopedRoute('jrc_contact_center_ivr')">{{
              t('VOICE.FULL')
            }}</RouterLink>
          </div>
          <details>
            <summary class="cursor-pointer font-medium">
              {{ t('VOICE.GUIDE') }}
            </summary>
            <ol class="mt-2 list-decimal space-y-2 pl-5">
              <li v-for="step in ['UNIT', 'MENU', 'TEST', 'CHECK']" :key="step">
                {{ t('VOICE.' + step) }}
              </li>
            </ol>
          </details>
        </section>
        <IvrDraftsPage />
      </div>
      <div
        v-if="visited.includes('local')"
        v-show="area === 'local'"
        class="flex min-h-0 flex-1 flex-col overflow-auto"
      >
        <FlowsPage v-if="administrator" :key="accountId" />
        <AgentFlowsPage v-else :key="accountId" />
      </div>
    </template>
  </div>
</template>
