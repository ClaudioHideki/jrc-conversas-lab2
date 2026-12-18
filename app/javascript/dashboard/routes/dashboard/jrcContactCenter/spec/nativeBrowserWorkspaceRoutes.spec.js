import { createMemoryHistory, createRouter } from 'vue-router';
import {
  nativeWorkspaceRoutes,
  isNativeWorkspaceRoute,
} from '../../../../../../../tests/playwright/fixtures/call-center-native/nativeWorkspaceRoutes.mjs';
import { validateLoggedInRoutes } from 'dashboard/helper/routeHelpers';
import { CONTACT_PERMISSIONS } from 'dashboard/constants/permissions';

vi.mock('dashboard/modules/search/components/SearchView.vue', () => ({
  default: { template: '<div />' },
}));

const resolve = name =>
  createRouter({
    history: createMemoryHistory(),
    routes: nativeWorkspaceRoutes,
  }).resolve({ name, params: { accountId: '58' } });

const actor = (permissions, overrides = {}) => ({
  accounts: [{ id: 58, status: 'active', permissions, ...overrides }],
});

describe('native browser workspace route contracts', () => {
  it.each([
    ['search', '/app/accounts/58/search'],
    ['ramal_index', '/app/accounts/58/ramal'],
    ['ramal_settings', '/app/accounts/58/ramal/configuracao'],
  ])('resolves the actual %s link without a placeholder', (name, path) => {
    const route = resolve(name);
    expect(route.name).toBe(name);
    expect(route.path).toBe(path);
    expect(route.params.accountId).toBe('58');
    expect(route.matched).toHaveLength(1);
    expect(isNativeWorkspaceRoute(route)).toBe(true);
  });

  it('retains native search access for an explicitly authorized contact user', () => {
    expect(
      validateLoggedInRoutes(resolve('search'), actor([CONTACT_PERMISSIONS]))
    ).toBeNull();
  });

  it('does not turn Call Center visibility into permission to search contacts', () => {
    expect(
      validateLoggedInRoutes(
        resolve('search'),
        actor(['jrc_contact_center_view'])
      )
    ).toBe('accounts/58/contact-center/operacao');
  });

  it('retains native administrator permission checks for webphone settings', () => {
    expect(
      validateLoggedInRoutes(
        resolve('ramal_settings'),
        actor(['administrator'])
      )
    ).toBeNull();
    expect(
      validateLoggedInRoutes(
        resolve('ramal_settings'),
        actor(['jrc_contact_center_view'])
      )
    ).toBe('accounts/58/contact-center/operacao');
  });

  it('denies an account that is absent from the current native membership', () => {
    expect(
      validateLoggedInRoutes(resolve('search'), {
        accounts: [
          { id: 59, status: 'active', permissions: ['administrator'] },
        ],
      })
    ).toBe('app/login');
  });

  it('preserves the native suspended-account redirect despite retained permission', () => {
    expect(
      validateLoggedInRoutes(
        resolve('search'),
        actor(['administrator'], { status: 'suspended' })
      )
    ).toBe('accounts/58/suspended');
  });

  it('does not exempt unrelated routes from the existing fixture guard', () => {
    expect(isNativeWorkspaceRoute({ name: 'unknown_workspace_target' })).toBe(
      false
    );
  });
});
