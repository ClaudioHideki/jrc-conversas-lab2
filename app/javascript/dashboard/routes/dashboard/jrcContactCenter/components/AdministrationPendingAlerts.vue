<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import Icon from 'dashboard/components-next/icon/Icon.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  context: { type: Object, required: true },
  query: { type: Object, default: () => ({}) },
});
const { t } = useI18n();
const sourceSection = computed(() =>
  ['integrations', 'pabx'].find(key =>
    props.context.cards?.some(card => card.key === key)
  )
);
const pendingAcw = computed(() => {
  const value = props.context.cards?.find(
    card => card.key === 'closures'
  )?.count;
  return Number.isSafeInteger(value) && value > 0 ? value : null;
});
const providerAlert = computed(() => {
  if (props.context.provider?.last_error === true)
    return t('JRC_CONTACT_CENTER.ADMIN.PENDING_ALERTS.SYNC_FAILED');
  if (props.context.provider?.configured === false)
    return t('JRC_CONTACT_CENTER.ADMIN.PENDING_ALERTS.NOT_CONFIGURED');
  return '';
});
const destination = section => ({
  name: 'jrc_contact_center_admin_section',
  params: { accountId: props.accountId, section },
  query: props.query,
});
</script>

<template>
  <div v-if="providerAlert || pendingAcw" class="min-w-0">
    <section
      class="h-full min-w-0 space-y-2 rounded-2xl border border-[#b7cbf4] bg-white p-4 text-[#07154d] shadow-[0_2px_4px_#1046ac38] dark:border-blue-900 dark:bg-[#10213f] dark:text-blue-50"
      data-administration-pending-alerts
    >
      <h2
        class="m-0 flex items-center gap-3 border-b border-blue-100 pb-2 text-lg font-extrabold tracking-tight dark:border-blue-900"
      >
        <Icon
          icon="i-lucide-bell"
          class="size-6 shrink-0 text-[#0a55ec] dark:text-blue-300"
        />
        {{ t('JRC_CONTACT_CENTER.ADMIN.PENDING_ALERTS.TITLE') }}
      </h2>
      <ul class="m-0 list-none space-y-3 p-0 text-sm">
        <li
          v-if="providerAlert"
          class="min-w-0 space-y-1"
          data-native-provider-alert
        >
          <p class="flex items-start gap-2">
            <Icon
              icon="i-lucide-triangle-alert"
              class="size-5 shrink-0 text-amber-700 dark:text-amber-300"
            />
            {{ providerAlert }}
          </p>
          <RouterLink
            v-if="sourceSection"
            :to="destination(sourceSection)"
            class="inline-flex min-h-9 items-center break-words rounded text-n-blue-11 underline focus-visible:ring-2 focus-visible:ring-n-blue-7"
            data-native-provider-alert-source
          >
            {{ t('JRC_CONTACT_CENTER.ADMIN.PENDING_ALERTS.PROVIDER_SOURCE') }}
          </RouterLink>
        </li>
        <li v-if="pendingAcw" class="min-w-0 space-y-1" data-native-acw-alert>
          <p>
            {{
              t('JRC_CONTACT_CENTER.ADMIN.PENDING_ALERTS.PENDING_ACW', {
                count: pendingAcw,
              })
            }}
          </p>
          <RouterLink
            v-if="context.capabilities?.supervise === true"
            :to="{
              name: 'jrc_contact_center_supervisor',
              params: { accountId },
              query,
            }"
            class="inline-flex min-h-9 items-center break-words rounded text-n-blue-11 underline focus-visible:ring-2 focus-visible:ring-n-blue-7"
            data-native-acw-alert-source
          >
            {{ t('JRC_CONTACT_CENTER.ADMIN.PENDING_ALERTS.ACW_SOURCE') }}
          </RouterLink>
        </li>
      </ul>
    </section>
  </div>
</template>
