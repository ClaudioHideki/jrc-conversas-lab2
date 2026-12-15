// Real components, production CSS and real authenticated Rails APIs. No API aliases.
import { createApp, h } from 'vue';
import { createStore } from 'vuex';
import { createPinia } from 'pinia';
import { createRouter, createWebHistory, RouterView } from 'vue-router';
import { createI18n } from 'vue-i18n';
import axios from 'axios';
import ControlDeskPage from 'dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue';
import messages from 'dashboard/i18n/locale/pt_BR';
import english from 'dashboard/i18n/locale/en';
import customRole from 'dashboard/store/modules/customRole';
import teams from 'dashboard/store/modules/teams';
import teamRoutes from 'dashboard/routes/dashboard/settings/teams/teams.routes';
import ConfirmDeleteModal from 'dashboard/components/widgets/modal/ConfirmDeleteModal.vue';
import WootInput from 'dashboard/components/widgets/forms/Input.vue';
import LoadingState from 'dashboard/components/widgets/LoadingState.vue';
import ModalHeader from 'dashboard/components/ModalHeader.vue';
import SnackbarContainer from 'dashboard/components/SnackbarContainer.vue';
import CustomRolesHome from 'dashboard/routes/dashboard/settings/customRoles/Index.vue';
import PendingAcwFixture from './PendingAcwFixture.vue';
import { routes as approvalRoutes } from 'dashboard/routes/dashboard/approvals/routes';
import {
  nativeWorkspaceRoutes,
  isNativeWorkspaceRoute,
} from './nativeWorkspaceRoutes.mjs';
import { routes as contactCenterRoutes } from 'dashboard/routes/dashboard/jrcContactCenter/routes';
import { routes as aiRoutes } from 'dashboard/routes/dashboard/jrcAI/routes';
import { routes as projectRoutes } from 'dashboard/routes/dashboard/jrcProjects/routes';
import { createIntegratedGuard } from 'dashboard/routes/dashboard/serviceDesk/helpers/nativeIntegration';
import ServiceDeskAPI from 'dashboard/api/serviceDesk';
import { validateLoggedInRoutes } from 'dashboard/helper/routeHelpers';
import '../../../../app/javascript/dashboard/assets/scss/app.scss';

const nativeNavigation = new URLSearchParams(window.location.search).has(
  'native_navigation'
);

const localIvrRoute = contactCenterRoutes[0].children.find(
  route => route.name === 'jrc_contact_center_ivr'
);
if (!localIvrRoute)
  throw new Error('Native IVR route missing from fixture source');

const localRecordingRoute = contactCenterRoutes[0].children.find(
  route => route.name === 'jrc_contact_center_recordings'
);
if (!localRecordingRoute)
  throw new Error('Native recording route missing from fixture source');

const localPabxRoute = contactCenterRoutes[0].children.find(
  route => route.name === 'jrc_contact_center_pabx'
);
if (!localPabxRoute)
  throw new Error('Native PABX route missing from fixture source');

window.chatwootConfig = {};
window.axios = axios;
Object.assign(
  axios.defaults.headers.common,
  Reflect.get(window, '__SYNTHETIC_AUTH__')
);
const router = createRouter({
  history: createWebHistory(),
  routes: [
    ...approvalRoutes,
    ...aiRoutes,
    ...projectRoutes,
    ...teamRoutes.routes.flatMap(parent =>
      parent.children
        .filter(child => child.path)
        .map(child => ({ ...child, path: `${parent.path}/${child.path}` }))
    ),
    {
      path: '/app/accounts/:accountId/synthetic-pending-acw/:callId',
      name: 'synthetic_pending_acw',
      component: PendingAcwFixture,
    },
    {
      path: '/app/accounts/:accountId/synthetic-hoya-acw/:callId',
      name: 'synthetic_hoya_acw',
      component: () => import('./HoyaAcwFixture.vue'),
    },
    ...(nativeNavigation ? contactCenterRoutes : []),
    {
      path: '/synthetic-access-denied',
      name: 'synthetic_access_denied',
      component: {
        template:
          '<p role="alert">Negado pela verificação nativa de rota no ambiente sintético.</p>',
      },
    },
    ...nativeWorkspaceRoutes,
    ...(!nativeNavigation
      ? [
          {
            ...localIvrRoute,
            path: contactCenterRoutes[0].path + '/' + localIvrRoute.path,
          },
          {
            ...localRecordingRoute,
            path: contactCenterRoutes[0].path + '/' + localRecordingRoute.path,
          },
          {
            ...localPabxRoute,
            path: contactCenterRoutes[0].path + '/' + localPabxRoute.path,
          },
          {
            path: '/app/accounts/:accountId/contact-center/control-desk',
            name: 'jrc_contact_center_control_desk',
            component: ControlDeskPage,
          },
          {
            path: '/app/accounts/:accountId/contact-center/control-desk/:section',
            name: 'jrc_contact_center_admin_section',
            component: ControlDeskPage,
          },
        ]
      : []),
    {
      path: '/app/accounts/:accountId/settings/custom-roles/list',
      name: 'custom_roles_list',
      component: CustomRolesHome,
    },
  ],
});
const store = createStore({
  modules: { customRole, teams },
  state: { nativeAccount: null, nativeUser: {} },
  mutations: {
    setNativeAccount: (state, account) => {
      state.nativeAccount = account;
    },
    setNativeUser: (state, user) => {
      state.nativeUser = {
        id: user.id,
        name: user.name,
        type: user.type,
        ui_settings: user.ui_settings,
        accounts: user.accounts.map(account => ({
          id: account.id,
          status: account.status,
          role: account.role,
          permissions: account.permissions,
          custom_role_id: account.custom_role_id,
        })),
      };
    },
  },
  getters: {
    getCurrentUser: state => state.nativeUser,
    getCurrentUserID: state => state.nativeUser.id,
    getSelectedChat: () => null,
    getCurrentRole: state =>
      state.nativeUser.accounts?.find(
        account =>
          Number(account.id) ===
          Number(router.currentRoute.value.params.accountId)
      )?.role,
    'accounts/getAccount': state => id =>
      Number(state.nativeAccount?.id) === Number(id)
        ? state.nativeAccount
        : undefined,

    'accounts/isRTL': () => false,
    'globalConfig/isACustomBrandedInstance': () => false,
    getCurrentAccountId: () =>
      Number(router.currentRoute.value.params.accountId),
    'accounts/isFeatureEnabledonAccount': state => (id, feature) =>
      Number(state.nativeAccount?.id) === Number(id) &&
      state.nativeAccount.features[feature] === true,
  },
});
// Test-only refresh of the same real authenticated APIs used by navigation; accepts no profile or grants as input.
const refreshNativeActor = async accountId => {
  const [account, profile] = await Promise.all([
    axios.get(`/api/v1/accounts/${accountId}`),
    axios.get('/api/v1/profile'),
  ]);
  store.commit('setNativeAccount', account.data);
  store.commit('setNativeUser', profile.data);
  return { account_id: account.data.id, user_id: profile.data.id };
};
Reflect.set(window, '__REFRESH_CC_NATIVE_ACTOR__', () =>
  refreshNativeActor(router.currentRoute.value.params.accountId)
);

// Reuse the production route definitions, components and guard factory with this
// harness's injected store. Both account/profile and Service Desk context remain
// actual authenticated APIs; no grants, responses or session context are forged.
const nativeServiceDeskGuard = createIntegratedGuard(
  store,
  async accountId => {
    await refreshNativeActor(accountId);
    return store.state.nativeAccount;
  },
  accountId => ServiceDeskAPI.context(accountId)
);
const registerNativeServiceDesk = async () => {
  if (store.state.nativeAccount?.features.jrc_service_desk !== true)
    return false;
  const { routes: nativeServiceDeskRoutes } = await import(
    'dashboard/routes/dashboard/serviceDesk/routes'
  );
  const layout = nativeServiceDeskRoutes.find(route =>
    route.children?.some(child => child.name === 'jrc_service_desk_new')
  );
  const denied = nativeServiceDeskRoutes.find(
    route => route.name === 'jrc_service_desk_denied'
  );
  if (!layout || !denied)
    throw new Error('Required native Service Desk routes missing');
  router.addRoute({
    ...layout,
    children: layout.children.map(child => ({
      ...child,
      beforeEnter: nativeServiceDeskGuard,
    })),
  });
  router.addRoute(denied);
  return true;
};

// Native permission consumer and production layout, backed by fresh authenticated APIs.
router.beforeEach(async to => {
  if (
    !nativeNavigation &&
    !isNativeWorkspaceRoute(to) &&
    ![
      'ramal_settings',
      'jrc_contact_center_ivr',
      'jrc_contact_center_recordings',
      'jrc_contact_center_pabx',
      'jrc_approvals',
    ].includes(to.name) &&
    !String(to.name).startsWith('settings_teams_')
  )
    return true;
  if (to.name === 'synthetic_access_denied') return true;
  await refreshNativeActor(to.params.accountId);
  if (to.name === 'settings_teams_list') await store.dispatch('teams/get');
  return validateLoggedInRoutes(to, store.getters.getCurrentUser)
    ? { name: 'synthetic_access_denied' }
    : true;
});
const app = createApp({
  render: () =>
    h(
      'main',
      { class: 'min-h-screen min-w-0 bg-n-background text-n-slate-12' },
      [
        h(
          'p',
          { class: 'border-b border-n-weak px-4 py-2 text-xs' },
          'AMBIENTE SINTÉTICO · APIs Rails reais · Nenhum PABX conectado'
        ),
        h(RouterView),
        h(SnackbarContainer),
      ]
    ),
});
app.component('woot-modal-header', ModalHeader);
app.component('woot-confirm-delete-modal', ConfirmDeleteModal);
app.component('woot-input', WootInput);
app.component('woot-loading-state', LoadingState);
router.isReady().then(async () => {
  // A native SD deep link is a selector only. The actual account/profile APIs
  // and the unchanged native guard still authorize it before mounting a form.
  const pathAccount = /^\/app\/accounts\/([1-9]\d*)(?:\/|$)/.exec(
    window.location.pathname
  )?.[1];
  const bootstrapAccount =
    router.currentRoute.value.params.accountId || pathAccount;
  if (!nativeNavigation && !store.state.nativeAccount) {
    await refreshNativeActor(bootstrapAccount);
  }
  // The popup and full-page link use the product's actual contact routes.
  // Load that native graph only for an account whose real API enables it.
  if (store.state.nativeAccount?.features.jrc_customer_master === true) {
    const modules = await Promise.all([
      import('dashboard/store/modules/contacts'),
      import('dashboard/store/modules/inboxes'),
      import('dashboard/store/modules/contactConversations'),
      import('shared/store/globalConfig'),
    ]);
    ['contacts', 'inboxes', 'contactConversations', 'globalConfig'].forEach(
      (name, index) => store.registerModule(name, modules[index].default)
    );
    const { routes } = await import(
      'dashboard/routes/dashboard/contacts/routes'
    );
    if (
      !routes.some(route =>
        route.children?.some(child => child.name === 'contacts_edit')
      )
    )
      throw new Error('Native contact route missing from fixture source');
    routes.forEach(route => router.addRoute(route));
    // Native company links in CRM and Service Desk must resolve to the actual
    // Cadastro Mestre routes, with their unchanged metadata and boundaries.
    const { routes: nativeCustomerRoutes } = await import(
      'dashboard/routes/dashboard/jrcCustomers/routes'
    );
    if (
      !['jrc_customer_companies', 'jrc_customer_company'].every(name =>
        nativeCustomerRoutes.some(route => route.name === name)
      )
    )
      throw new Error(
        'Required native company routes missing from fixture source'
      );
    nativeCustomerRoutes.forEach(route => router.addRoute(route));
    // Register the unchanged product routes so native customer-list links
    // resolve to their actual destinations; all native guards are retained.
    const { default: crmStore } = await import('dashboard/store/crm');
    store.registerModule('jrcCrm', crmStore);
    const { default: crm, createCrmGuard } = await import(
      'dashboard/routes/dashboard/crm/crm.routes'
    );
    const nativeCrmGuard = createCrmGuard(store, refreshNativeActor);
    const names = crm.routes
      .flatMap(parent => parent.children || [])
      .map(row => row.name);
    if (
      !['crm_deals', 'crm_contracts', 'crm_activities'].every(name =>
        names.includes(name)
      )
    )
      throw new Error('Required native CRM record routes missing');
    crm.routes.forEach(route =>
      router.addRoute({ ...route, beforeEnter: nativeCrmGuard })
    );
  }
  await registerNativeServiceDesk();
  if (
    bootstrapAccount &&
    !router.currentRoute.value.name &&
    router.resolve(router.currentRoute.value.fullPath).matched.length
  )
    await router.replace(router.currentRoute.value.fullPath);
  app
    .use(store)
    .use(
      createI18n({
        legacy: false,
        locale: 'pt_BR',
        fallbackLocale: 'en',
        messages: { pt_BR: messages, en: english },
      })
    )
    .mount('#app');
});
app.use(createPinia());
app.use(router);
