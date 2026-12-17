import { frontendURL } from 'dashboard/helper/URLHelper';

const component = () => import('./CulturePage.vue');
const meta = { permissions: ['administrator', 'agent', 'custom_role'] };

export const routes = [
  {
    path: frontendURL('accounts/:accountId/manuais-e-cultura'),
    name: 'jrc_culture_catalog',
    component,
    meta,
    props: { view: 'catalog' },
  },
  {
    path: frontendURL('accounts/:accountId/manuais-e-cultura/administracao'),
    name: 'jrc_culture_administration',
    component,
    meta,
    props: { view: 'administration' },
  },
  {
    path: frontendURL('accounts/:accountId/manuais-e-cultura/novo-documento'),
    name: 'jrc_culture_new',
    component,
    meta,
    props: { view: 'new' },
  },
];
