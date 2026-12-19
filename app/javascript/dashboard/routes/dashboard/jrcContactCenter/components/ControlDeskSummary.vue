<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import Icon from 'dashboard/components-next/icon/Icon.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  context: { type: Object, required: true },
});
const { t } = useI18n();
const label = key => t(`JRC_CONTACT_CENTER.DESK_HOME.${key}`);
const providerSlot = ref(null);
const provider = computed(() => props.context.provider);
const status = computed(() => {
  if (provider.value.last_error) return label('SYNC_FAILED');
  return label(provider.value.configured ? 'PENDING' : 'DISCONNECTED');
});
const syncTime = computed(() => {
  const stamp = provider.value.last_sync_at;
  if (!stamp || !Number.isFinite(Date.parse(stamp))) return label('NO_SYNC');
  return new Date(stamp).toLocaleString('pt-BR', {
    dateStyle: 'short',
    timeStyle: 'short',
  });
});
onMounted(() => {
  providerSlot.value = document.getElementById('jrc-desk-provider');
});

const totals = ref({});
const cards = computed(() => props.context.cards ?? []);
const indicators = computed(() =>
  [
    ['numbers', 'i-lucide-phone', 'NUMBERS'],
    ['extensions', 'i-lucide-users', 'EXTENSIONS'],
    ['queues', 'i-lucide-layers', 'QUEUES'],
    ['ivr', 'i-lucide-network', 'IVR'],
  ].flatMap(([key, icon, title]) => {
    const card = cards.value.find(row => row.key === key);
    if (!card) return [];
    const value = card.count_error ? null : (card.count ?? totals.value[key]);
    const unavailable = value === null || value === undefined;
    return [{ key, icon, title: label(title), value, unavailable }];
  })
);

let generation = 0;
const readTotal = async (key, request, version) => {
  try {
    const result = await request();
    const total = result.data?.meta?.total;
    if (
      result.data?.account_id != null &&
      String(result.data.account_id) !== String(props.accountId)
    )
      return;
    if (version === generation && Number.isSafeInteger(total) && total >= 0) {
      totals.value[key] = total;
    }
  } catch {
    // One unavailable source must not block the other indicators.
    if (version === generation) totals.value[key] = null;
  }
};
watch(
  [() => props.accountId, () => props.context],
  () => {
    generation += 1;
    totals.value = {};
    const account = props.accountId;
    const page = { page: 1, per_page: 1 };
    const needsTotal = key =>
      cards.value.some(
        card => card.key === key && card.count === null && !card.count_error
      );
    if (
      needsTotal('extensions') &&
      props.context.capabilities.administer === true
    ) {
      readTotal(
        'extensions',
        () => API.administrativeList(account, 'extensions', page),
        generation
      );
    }
    if (needsTotal('ivr') && props.context.capabilities.configure === true) {
      readTotal('ivr', () => API.ivrDrafts(account, page), generation);
    }
  },
  { immediate: true }
);
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <Teleport v-if="providerSlot" :to="providerSlot">
    <span
      class="inline-flex items-center gap-2 rounded-2xl border border-white/60 bg-white/95 px-4 py-3 text-sm font-bold text-[#091847] shadow-md dark:bg-[#0a2248] dark:text-white"
    >
      <span
        class="size-3 rounded-full"
        :class="provider.last_error ? 'bg-red-600' : 'bg-amber-500'"
      />
      {{ label('PABX') }} · {{ status }}
    </span>
  </Teleport>
  <section
    :aria-label="label('COUNTS')"
    class="grid grid-cols-2 gap-2.5 sm:grid-cols-3 lg:flex lg:flex-wrap xl:min-h-[76px]"
    data-desk-indicators
  >
    <div
      class="col-span-2 flex min-w-0 items-center gap-3 rounded-2xl border border-amber-200 bg-gradient-to-b from-white to-amber-50 px-4 py-3 shadow-[0_2px_5px_#154bba38] sm:col-span-1 lg:flex-[1.35_1_10rem] dark:border-amber-700 dark:from-[#172749] dark:to-[#302714]"
    >
      <Icon
        :icon="
          provider.last_error ? 'i-lucide-circle-x' : 'i-lucide-circle-alert'
        "
        class="size-8 shrink-0"
        :class="
          provider.last_error
            ? 'text-red-600 dark:text-red-300'
            : 'text-amber-700 dark:text-amber-300'
        "
      />
      <div>
        <strong class="block text-lg font-extrabold">{{
          label('PABX')
        }}</strong>
        <span class="block text-sm leading-tight">{{ status }}</span>
      </div>
    </div>
    <div
      v-for="item in indicators"
      :key="item.key"
      :data-indicator="item.key"
      class="flex min-w-0 items-center justify-center gap-2 rounded-2xl border border-[#becefa] bg-gradient-to-br from-white to-[#f5f9ff] px-2 py-2 shadow-[0_2px_5px_#154bba38] lg:flex-[1_1_7rem] dark:border-blue-900 dark:from-[#142443] dark:to-[#10213f]"
    >
      <Icon
        :icon="item.icon"
        class="size-6 shrink-0 text-[#0a55ec] xl:size-9 dark:text-blue-300"
      />
      <div>
        <strong
          class="block text-2xl font-extrabold leading-tight"
          :title="item.unavailable ? label('NO_DATA') : undefined"
          :aria-label="item.unavailable ? label('NO_DATA') : undefined"
          >{{ item.value ?? '—' }}</strong
        >
        <span class="block text-sm font-medium leading-tight">{{
          item.title
        }}</span>
      </div>
    </div>
    <div
      class="col-span-2 flex min-w-0 items-center gap-3 rounded-2xl border border-[#becefa] bg-gradient-to-br from-white to-[#f5f9ff] px-4 py-3 shadow-[0_2px_5px_#154bba38] sm:col-span-1 lg:flex-[1.35_1_10rem] dark:border-blue-900 dark:from-[#142443] dark:to-[#10213f]"
    >
      <Icon
        icon="i-lucide-refresh-cw"
        class="size-8 shrink-0 text-[#0a55ec] dark:text-blue-300"
      />
      <div>
        <strong class="block text-sm font-bold">{{ label('SYNC') }}</strong>
        <span class="block text-sm">{{ syncTime }}</span>
      </div>
    </div>
  </section>
</template>
