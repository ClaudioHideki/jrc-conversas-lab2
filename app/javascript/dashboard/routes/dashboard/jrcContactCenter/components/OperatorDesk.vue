<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import BrdSuite from './BrdSuite.vue';
import OperatorSession from './OperatorSession.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  context: { type: Object, required: true },
});
const { tm, rt } = useI18n();
const label = key => rt(tm('JRC_CONTACT_CENTER.OPERATOR_DESK')[key]);
const units = computed(() => props.context.operator.units);
const unit = ref(units.value.length === 1 ? units.value[0].id : '');
watch(
  [() => props.accountId, units],
  ([account, list], [previous]) => {
    if (account !== previous || !list.some(item => item.id === unit.value)) {
      unit.value = list.length === 1 ? list[0].id : '';
    }
  },
  { flush: 'sync' }
);
const links = computed(() => {
  const { cards, capabilities } = props.context;
  return [
    { key: 'NUMBERS', section: 'numbers', icon: 'i-lucide-phone' },
    {
      key: 'MONITOR',
      page: 'supervisor',
      allowed: capabilities.supervise,
      icon: 'i-lucide-activity',
    },
    {
      key: 'REPORTS',
      page: 'reports',
      allowed: capabilities.reports,
      icon: 'i-lucide-chart-column',
    },
    { key: 'SETTINGS', section: 'pabx', icon: 'i-lucide-server' },
  ].filter(
    item => item.allowed || cards.some(card => card.key === item.section)
  );
});
</script>

<template>
  <section class="space-y-4" data-operator-desk>
    <div class="flex flex-wrap items-end justify-between gap-3">
      <label
        v-if="units.length"
        class="grid w-full gap-1 text-sm font-semibold sm:max-w-sm"
      >
        {{ label('UNIT') }}
        <select
          v-model="unit"
          class="mb-0 w-full rounded-lg border border-n-weak bg-n-solid-2 text-sm text-n-slate-12"
        >
          <option disabled value="">{{ label('CHOOSE') }}</option>
          <option v-for="item in units" :key="item.id" :value="item.id">
            {{ item.name }}
          </option>
        </select>
      </label>
      <nav class="flex flex-wrap gap-2">
        <RouterLink
          v-for="link in links"
          :key="link.key"
          :to="{
            name: 'jrc_contact_center_' + (link.page || 'admin_section'),
            params: link.section
              ? { accountId, section: link.section }
              : { accountId },
          }"
          class="inline-flex items-center gap-1.5 rounded-lg border border-n-weak bg-n-solid-2 px-3 py-2 text-sm font-medium text-n-blue-11 hover:bg-n-blue-2"
        >
          <span :class="link.icon" class="size-4" />{{ label(link.key) }}
        </RouterLink>
      </nav>
    </div>
    <div
      v-if="!units.length"
      class="rounded-xl border border-n-amber-6 bg-n-amber-2 p-5 text-sm text-n-amber-12"
      role="status"
    >
      <h2 class="mb-1 flex items-center gap-2 text-base font-bold">
        <span class="i-lucide-shield-alert size-5" />{{ label('SETUP') }}
      </h2>
      <p class="m-0">{{ label(context.operator.reason || 'SCOPE') }}</p>
    </div>
    <OperatorSession
      v-else-if="units.find(item => item.id === unit)?.individual"
      :key="accountId + '-personal-' + unit"
      :account-id="accountId"
      :unit="unit"
    />
    <BrdSuite
      v-else-if="unit"
      :key="accountId + '-' + unit"
      :account-id="accountId"
      resource="operator"
      :operator-unit="unit"
    />
  </section>
</template>
