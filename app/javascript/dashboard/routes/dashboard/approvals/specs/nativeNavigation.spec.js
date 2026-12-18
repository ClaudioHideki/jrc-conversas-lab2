import crm, { createCrmGuard } from 'dashboard/routes/dashboard/crm/crm.routes';
const mock = vi.hoisted(() => ({
  dispatch: vi.fn(),
  getters: {
    getCurrentUser: { accounts: [] },
    getCurrentAccount: {},
    'accounts/isFeatureEnabledonAccount': vi.fn(),
  },
}));
vi.mock('dashboard/store', () => ({ default: mock }));
describe('E4 commercial route context regression', () => {
  beforeEach(() => {
    mock.dispatch.mockResolvedValue();
    mock.getters['accounts/isFeatureEnabledonAccount'].mockReturnValue(true);
  });
  it('uses the target account profile on a cold route, without requiring a previously committed route', async () => {
    mock.getters.getCurrentAccount = {};
    mock.getters.getCurrentUser = {
      accounts: [{ id: 17, permissions: ['jrc_crm'] }],
    };
    const guard = crm.routes[0].beforeEnter;
    expect(await guard({ params: { accountId: '17' } })).toBe(true);
  });
  it('never borrows CRM permission from another current account', async () => {
    mock.getters.getCurrentAccount = { id: 18, permissions: ['jrc_crm'] };
    mock.getters.getCurrentUser = {
      accounts: [
        { id: 17, permissions: [] },
        { id: 18, permissions: ['jrc_crm'] },
      ],
    };
    expect(
      await crm.routes[0].beforeEnter({ params: { accountId: '17' } })
    ).toBe('/app/accounts/17/dashboard');
  });
  it('still denies a disabled commercial module', async () => {
    mock.getters.getCurrentUser = {
      accounts: [{ id: 17, permissions: ['jrc_crm'] }],
    };
    mock.getters['accounts/isFeatureEnabledonAccount'].mockReturnValue(false);
    expect(
      await crm.routes[0].beforeEnter({ params: { accountId: '17' } })
    ).toBe('/app/accounts/17/dashboard');
  });
});

describe('the same native CRM guard with an explicitly supplied authenticated store', () => {
  it('awaits the target account refresh and does not consult a different global store', async () => {
    mock.dispatch.mockClear();
    const nativeStore = {
      getters: {
        getCurrentUser: { accounts: [] },
        'accounts/isFeatureEnabledonAccount': vi.fn().mockReturnValue(true),
      },
    };
    const refresh = vi.fn().mockImplementation(async accountId => {
      await Promise.resolve();
      nativeStore.getters.getCurrentUser = {
        accounts: [{ id: Number(accountId), permissions: ['jrc_crm'] }],
      };
    });
    expect(
      await createCrmGuard(
        nativeStore,
        refresh
      )({ params: { accountId: '17' } })
    ).toBe(true);
    expect(refresh).toHaveBeenCalledExactlyOnceWith('17');
    expect(
      nativeStore.getters['accounts/isFeatureEnabledonAccount']
    ).toHaveBeenCalledExactlyOnceWith(17, 'jrc_crm');
    expect(mock.dispatch).not.toHaveBeenCalled();
  });

  it('rejects withdrawn target access and a disabled feature without borrowing another account grant', async () => {
    const enabled = vi.fn().mockReturnValue(true);
    const nativeStore = {
      getters: {
        getCurrentUser: {
          accounts: [
            { id: 17, permissions: [] },
            { id: 18, permissions: ['jrc_crm'] },
          ],
        },
        'accounts/isFeatureEnabledonAccount': enabled,
      },
    };
    const refresh = vi.fn().mockResolvedValue();
    const guard = createCrmGuard(nativeStore, refresh);
    expect(await guard({ params: { accountId: '17' } })).toBe(
      '/app/accounts/17/dashboard'
    );
    nativeStore.getters.getCurrentUser = {
      accounts: [{ id: 17, permissions: ['jrc_crm'] }],
    };
    enabled.mockReturnValue(false);
    expect(await guard({ params: { accountId: '17' } })).toBe(
      '/app/accounts/17/dashboard'
    );
    expect(refresh).toHaveBeenCalledTimes(2);
  });

  it('propagates a failed fresh read instead of accepting a cached grant', async () => {
    const enabled = vi.fn().mockReturnValue(true);
    const nativeStore = {
      getters: {
        getCurrentUser: { accounts: [{ id: 17, permissions: ['jrc_crm'] }] },
        'accounts/isFeatureEnabledonAccount': enabled,
      },
    };
    const refresh = vi
      .fn()
      .mockRejectedValue(new Error('SYNTHETIC account refresh unavailable'));
    await expect(
      createCrmGuard(nativeStore, refresh)({ params: { accountId: '17' } })
    ).rejects.toThrow('SYNTHETIC account refresh unavailable');
    expect(enabled).not.toHaveBeenCalled();
  });
});
