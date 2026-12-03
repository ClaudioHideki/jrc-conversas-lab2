<script setup>
import { useI18n } from 'vue-i18n';
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import JrcContactCenterAPI from 'dashboard/api/jrcContactCenter';
import { useMapGetter } from 'dashboard/composables/store';
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import VisualShowcasePage from '../../components/visual/VisualShowcasePage.vue';
import { contactCenterScreen } from '../../demo/contactCenterVisualCatalog';
import CallWorkspace from '../CallWorkspace.vue';

const { t } = useI18n();

const route = useRoute();
const user = useMapGetter('getCurrentUser');
const context = ref(null);
const failed = ref(false);
const accountId = computed(() => route.params.accountId);
const authorityKey = computed(() =>
  JSON.stringify([
    accountId.value,
    user.value?.id,
    user.value?.type,
    accountMembershipAccess(
      user.value?.accounts?.find(
        row => String(row.id) === String(accountId.value)
      )
    ),
  ])
);
const callId = computed(() =>
  Number(route.params.callId || route.query.callId)
);
const hasCall = computed(
  () => Number.isInteger(callId.value) && callId.value > 0
);

let generation = 0;
watch(
  authorityKey,
  async () => {
    generation += 1;
    const version = generation;
    context.value = null;
    failed.value = false;
    if (!user.value?.id) return;
    const id = String(accountId.value);
    try {
      const { data } = await JrcContactCenterAPI.context(id);
      if (version !== generation) return;
      if (String(data.account_id) !== id)
        throw new Error('native_call_context_account_mismatch');
      context.value = data;
    } catch {
      if (version === generation) failed.value = true;
    }
  },
  { immediate: true, flush: 'sync' }
);
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <div>
    <VisualShowcasePage
      v-if="!hasCall"
      :screen="contactCenterScreen('call', t)"
    />
    <section v-if="hasCall && user?.id" class="px-4 pb-6 sm:px-6">
      <CallWorkspace
        :key="`${authorityKey}-${callId}`"
        :account-id="accountId"
        :call-id="callId"
        :context="context"
      />
    </section>
    <p
      v-if="failed"
      role="alert"
      class="px-4 py-2 text-sm text-n-ruby-11 sm:px-6"
      data-call-context-error
    >
      {{ t('JRC_CONTACT_CENTER.VISUAL.CONTEXTO_OPERACIONAL_INDISPONIVEL') }}
    </p>
  </div>
</template>
