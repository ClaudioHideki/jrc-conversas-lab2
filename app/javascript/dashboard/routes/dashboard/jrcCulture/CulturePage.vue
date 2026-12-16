<script setup>
import { useRouter } from 'vue-router';
import { useAccount } from 'dashboard/composables/useAccount';
import CultureApp from '../../../../portal/culture/App.vue';

defineProps({ view: { type: String, required: true } });
const { accountId, accountScopedRoute } = useAccount();
const router = useRouter();

function navigate(screen) {
  router.push(accountScopedRoute(`jrc_culture_${screen}`));
}
</script>

<template>
  <CultureApp
    v-if="accountId"
    :key="accountId"
    :account-id="accountId"
    :view="view"
    @navigate="navigate"
  />
</template>
