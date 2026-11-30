<script setup>
import { computed, provide } from 'vue';
import { useStore } from 'vuex';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import ModuleTabs from 'dashboard/components-next/navigation/ModuleTabs.vue';
import { crmControlClasses } from './crmControlClasses';
const route = useRoute();
const store = useStore();
const { t } = useI18n();
const listingTitle = computed(() => {
  if (route.name === 'crm_leads') return t('CRM.NAV.LEADS');
  if (route.name === 'crm_deals') return t('CRM.NAV.DEALS');
  if (route.name === 'crm_funnel') return t('CRM.SALES_FUNNEL.TITLE');
  return '';
});
provide('crmListingHeader', true);
/* eslint-disable vue/no-bare-strings-in-template, @intlify/vue-i18n/no-raw-text */
const navigation = [
  {
    name: 'crm_dashboard',
    label: 'Visão Geral',
    icon: 'i-lucide-layout-dashboard',
    tone: 'blue',
  },
  {
    name: 'crm_indicators',
    label: 'Indicadores',
    icon: 'i-lucide-chart-no-axes-combined',
    tone: 'cyan',
  },
  {
    name: 'crm_leads',
    label: 'Leads',
    icon: 'i-lucide-user-round-plus',
    tone: 'violet',
  },
  {
    name: 'crm_deals',
    label: 'Negócios',
    icon: 'i-lucide-handshake',
    tone: 'amber',
  },
  {
    name: 'crm_funnel',
    label: 'Funil',
    icon: 'i-lucide-filter',
    tone: 'violet',
  },
  {
    name: 'crm_wallet',
    label: 'Minha Carteira',
    icon: 'i-lucide-briefcase-business',
    tone: 'blue',
  },
  {
    name: 'crm_activities',
    label: 'Atividades',
    icon: 'i-lucide-calendar-check-2',
    tone: 'amber',
  },
  {
    name: 'crm_calendar',
    label: 'Agenda',
    icon: 'i-lucide-calendar-days',
    tone: 'violet',
  },
  {
    name: 'crm_products',
    label: 'Produtos',
    icon: 'i-lucide-package',
    tone: 'teal',
  },
  {
    name: 'crm_proposals',
    label: 'Propostas',
    icon: 'i-lucide-file-signature',
    tone: 'rose',
  },
  {
    name: 'crm_orders',
    label: 'Pedidos',
    icon: 'i-lucide-shopping-cart',
    tone: 'teal',
  },
  {
    name: 'crm_contracts',
    label: 'Contratos',
    icon: 'i-lucide-file-check-2',
    tone: 'blue',
  },
  { name: 'crm_goals', label: 'Metas', icon: 'i-lucide-target', tone: 'cyan' },
  {
    name: 'crm_commissions',
    label: 'Comissões',
    icon: 'i-lucide-badge-dollar-sign',
    tone: 'amber',
  },
  {
    name: 'crm_management',
    label: 'Gestão de Equipe',
    icon: 'i-lucide-users-round',
    tone: 'violet',
  },
  {
    name: 'crm_settings',
    label: 'Configurações',
    icon: 'i-lucide-settings',
    tone: 'blue',
  },
];

const settingsTabs = ['pipelines', 'structure', 'reasons', 'general'];
const visibleNavigation = computed(() =>
  navigation.filter(
    item =>
      !['crm_management', 'crm_settings'].includes(item.name) ||
      store.getters.getCurrentRole === 'administrator'
  )
);
const entry = item => ({
  ...item,
  key: item.name,
  to: { name: item.name },
  tone: route.name === item.name && listingTitle.value ? 'blue' : item.tone,
});
const primary = computed(() =>
  visibleNavigation.value
    .filter(item => item.name === 'crm_dashboard')
    .map(entry)
);
const groups = computed(() =>
  [
    {
      key: 'sales',
      label: t('CRM.NAVIGATION.SALES'),
      icon: 'i-lucide-chart-no-axes-combined',
      tone: 'blue',
      keys: [
        'crm_indicators',
        'crm_leads',
        'crm_deals',
        'crm_funnel',
        'crm_products',
        'crm_proposals',
        'crm_orders',
        'crm_contracts',
      ],
    },
    {
      key: 'routine',
      label: t('CRM.NAVIGATION.ROUTINE'),
      icon: 'i-lucide-calendar-check',
      tone: 'blue',
      keys: ['crm_wallet', 'crm_activities', 'crm_calendar'],
    },
    {
      key: 'management',
      label: t('CRM.NAVIGATION.SALES_MANAGEMENT'),
      icon: 'i-lucide-users-round',
      tone: 'teal',
      keys: ['crm_management', 'crm_goals', 'crm_commissions'],
    },
    {
      key: 'settings',
      alignEnd: true,
      label: t('CRM.NAVIGATION.CONFIGURATION'),
      icon: 'i-lucide-settings',
      tone: 'blue',
      keys: ['crm_settings'],
    },
  ].map(group => {
    const items = group.keys
      .map(key => visibleNavigation.value.find(item => item.name === key))
      .filter(Boolean)
      .map(item => ({
        ...entry(item),
        description: t('CRM.NAV_DESCRIPTIONS.' + item.name),
      }));
    return {
      ...group,
      entries:
        group.key === 'settings' && items.length
          ? settingsTabs.map(section => ({
              ...items[0],
              key:
                section === 'structure'
                  ? 'crm_settings'
                  : `crm_settings:${section}`,
              label:
                section === 'pipelines'
                  ? t('CRM.PIPELINE_LAYOUT.TITLE')
                  : t('CRM.HOMOLOGATION.SETTINGS_TABS.' + section),
              description: t('CRM.NAV_DESCRIPTIONS.' + section),
              to: {
                name: 'crm_settings',
                query: section === 'structure' ? {} : { section },
              },
            }))
          : items,
    };
  })
);
const activeKey = computed(() => {
  if (
    route.name === 'crm_settings' &&
    route.query?.section !== 'structure' &&
    settingsTabs.includes(route.query?.section)
  ) {
    return `crm_settings:${route.query.section}`;
  }
  return (
    {
      crm_order_new: 'crm_orders',
      crm_contract_new: 'crm_contracts',
      crm_contract_templates: 'crm_contracts',
    }[route.name] || route.name
  );
});
</script>

<template>
  <div
    class="jrc-crm-shell flex h-full min-w-0 flex-1 flex-col bg-n-background text-n-slate-12"
    :class="crmControlClasses"
  >
    <header
      class="jrc-crm-top relative shrink-0 border-b border-n-weak bg-n-solid-2 px-4 sm:px-6"
      :class="listingTitle ? 'pt-2.5' : 'pt-4'"
    >
      <div
        aria-hidden="true"
        class="pointer-events-none absolute inset-0 bg-[radial-gradient(circle_at_70%_-20%,rgba(139,92,246,.13),transparent_38%),radial-gradient(circle_at_45%_-30%,rgba(8,124,240,.12),transparent_35%)]"
      />
      <div
        class="relative flex flex-wrap items-center justify-between gap-2"
        :class="listingTitle ? 'mb-2' : 'mb-2.5'"
      >
        <div class="flex min-w-0 items-center gap-3">
          <span
            class="flex shrink-0 items-center justify-center bg-gradient-to-br from-[#0d8cff] to-[#075fc8] text-white shadow-[0_10px_28px_rgba(8,124,240,0.28)]"
            :class="listingTitle ? 'size-9 rounded-xl' : 'size-11 rounded-2xl'"
          >
            <i class="i-lucide-chart-no-axes-combined size-5" />
          </span>
          <div class="min-w-0">
            <h1
              class="truncate text-xl font-bold tracking-tight text-n-slate-12"
            >
              CRM Comercial<span v-if="listingTitle">
                / {{ listingTitle }}</span
              >
            </h1>
          </div>
        </div>
        <div
          v-if="listingTitle"
          id="crm-listing-actions"
          class="flex flex-wrap gap-2"
        />
        <RouterLink
          v-else
          :to="{ name: 'crm_leads', query: { new: '1' } }"
          class="inline-flex shrink-0 items-center gap-2 rounded-xl bg-n-brand px-4 py-2.5 text-sm font-semibold text-white shadow-sm transition hover:brightness-110 focus-visible:ring-2 focus-visible:ring-n-blue-8"
        >
          <i class="i-lucide-plus size-4" /> Novo lead
        </RouterLink>
      </div>
      <ModuleTabs
        compact
        class="relative mb-2"
        :label="t('CRM.NAVIGATION.LABEL')"
        :items="primary"
        :groups="groups"
        :active-key="activeKey"
      />
    </header>
    <main class="min-h-0 flex-1 overflow-auto">
      <RouterView :key="route.params.accountId" />
    </main>
  </div>
</template>
