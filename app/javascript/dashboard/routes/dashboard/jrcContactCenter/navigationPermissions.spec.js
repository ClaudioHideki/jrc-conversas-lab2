import { describe, expect, it } from 'vitest';
import {
  defaultRedirectPage,
  routeIsAccessibleFor,
  validateLoggedInRoutes,
} from 'dashboard/helper/routeHelpers';
import { getUserPermissions } from 'dashboard/helper/permissionsHelper';
import { routes } from './routes';

const children = routes[0].children;
const named = name => children.find(route => route.name === name);

describe('Call Center native route permissions', () => {
  it('limits navigation without module access to the two Control Desk routes', () => {
    const accessible = children.filter(
      route =>
        route.name &&
        routeIsAccessibleFor(route, ['jrc_control_desk_navigation'])
    );
    expect(accessible.map(route => route.name).sort()).toEqual([
      'jrc_contact_center_admin_section',
      'jrc_contact_center_control_desk',
    ]);
  });

  it('does not use legacy role markers to bypass effective Call Center access', () => {
    ['administrator', 'agent', 'custom_role'].forEach(marker => {
      expect(routeIsAccessibleFor(routes[0], [marker])).toBe(false);
      expect(
        routeIsAccessibleFor(named('jrc_contact_center_settings'), [marker])
      ).toBe(false);
    });
    expect(
      routeIsAccessibleFor(routes[0], [
        'custom_role',
        'jrc_contact_center_view',
      ])
    ).toBe(true);
  });

  it('accepts supervision inherited in the authenticated account permissions', () => {
    const user = {
      accounts: [
        { id: 1, permissions: ['custom_role', 'jrc_contact_center_supervise'] },
        { id: 2, permissions: ['jrc_contact_center_configure'] },
      ],
    };
    const permissions = getUserPermissions(user, 1);
    expect(
      routeIsAccessibleFor(named('jrc_contact_center_supervisor'), permissions)
    ).toBe(true);
    expect(
      routeIsAccessibleFor(named('jrc_contact_center_settings'), permissions)
    ).toBe(false);
  });

  it('does not override a denied report using supervision or configuration', () => {
    expect(
      routeIsAccessibleFor(named('jrc_contact_center_reports'), [
        'jrc_contact_center_supervise',
        'jrc_contact_center_configure',
      ])
    ).toBe(false);
    expect(
      routeIsAccessibleFor(named('jrc_contact_center_reports'), [
        'jrc_contact_center_reports',
      ])
    ).toBe(true);
  });

  it('separates recording access from reporting and configuration', () => {
    expect(
      routeIsAccessibleFor(named('jrc_contact_center_recordings'), [
        'jrc_contact_center_reports',
        'jrc_contact_center_configure',
      ])
    ).toBe(false);
    expect(
      routeIsAccessibleFor(named('jrc_contact_center_recordings'), [
        'jrc_contact_center_recordings_view',
      ])
    ).toBe(true);
  });
});

describe('Call Center-only application landing', () => {
  const dashboard = {
    name: 'home',
    params: { accountId: 2 },
    meta: { permissions: ['agent', 'administrator', 'conversation_manage'] },
  };

  it('redirects an explicit Call Center-only role to its authorized native route', () => {
    const permissions = ['custom_role', 'jrc_contact_center_view'];
    const user = { accounts: [{ id: 2, status: 'active', permissions }] };
    expect(routeIsAccessibleFor(dashboard, permissions)).toBe(false);
    expect(validateLoggedInRoutes(dashboard, user)).toBe(
      'accounts/2/contact-center/operacao'
    );
    expect(
      validateLoggedInRoutes(
        { ...named('jrc_contact_center_cockpit'), params: { accountId: 2 } },
        user
      )
    ).toBeNull();
    expect(permissions).toEqual(['custom_role', 'jrc_contact_center_view']);
  });

  it.each([
    ['agent', 'dashboard'],
    ['jrc_crm', 'crm/dashboard'],
    ['jrc_service_desk_module_view', 'service-desk'],
  ])('preserves the existing %s landing priority', (permission, target) => {
    expect(
      defaultRedirectPage(dashboard, ['jrc_contact_center_view', permission])
    ).toBe(`accounts/2/${target}`);
  });

  it('does not infer module access from a different Call Center action', () => {
    const permissions = ['custom_role', 'jrc_contact_center_quality_review'];
    expect(defaultRedirectPage(dashboard, permissions)).toBe(
      'accounts/2/dashboard'
    );
    expect(
      routeIsAccessibleFor(named('jrc_contact_center_cockpit'), permissions)
    ).toBe(false);
  });

  it('does not borrow the view right from a different account', () => {
    const user = {
      accounts: [
        {
          id: 1,
          status: 'active',
          permissions: ['custom_role', 'jrc_contact_center_view'],
        },
      ],
    };
    expect(
      validateLoggedInRoutes(
        { ...named('jrc_contact_center_cockpit'), params: { accountId: 2 } },
        user
      )
    ).toBe('app/login');
  });
});
