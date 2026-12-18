import { beforeEach, describe, expect, it, vi } from 'vitest';
import { actions } from '../../notifications/actions';
import NotificationsAPI from 'dashboard/api/notifications';
import types from 'dashboard/store/mutation-types';

vi.mock('dashboard/api/notifications', () => ({
  default: { read: vi.fn() },
}));

const input = {
  id: 9,
  primaryActorType: 'JrcContactCenter::EndingDestinationExecution',
  primaryActorId: 12,
  unreadCount: 2,
  requireSuccess: true,
};
const context = () => ({
  commit: vi.fn(),
  state: { accessVersion: 3 },
  rootGetters: { getCurrentAccountId: 1, getCurrentUserID: 7 },
});

describe('explicit native ending notice read acknowledgement', () => {
  beforeEach(() => vi.clearAllMocks());

  it('acknowledges only the successful native API and commits the existing read mutations', async () => {
    const current = context();
    NotificationsAPI.read.mockResolvedValue({ status: 200 });
    await expect(actions.read(current, input)).resolves.toBe(true);
    expect(NotificationsAPI.read).toHaveBeenCalledWith(
      input.primaryActorType,
      input.primaryActorId
    );
    expect(current.commit).toHaveBeenCalledWith(types.READ_NOTIFICATION, {
      id: 9,
      read_at: expect.any(Date),
    });
    expect(current.commit).toHaveBeenLastCalledWith(
      types.SET_NOTIFICATIONS_UI_FLAG,
      { isUpdating: false }
    );
  });

  it('rejects an unavailable native read without claiming the notice was read', async () => {
    const current = context();
    const error = new Error('SYNTHETIC unavailable read');
    NotificationsAPI.read.mockRejectedValue(error);
    await expect(actions.read(current, input)).rejects.toBe(error);
    expect(current.commit).not.toHaveBeenCalledWith(
      types.READ_NOTIFICATION,
      expect.anything()
    );
    expect(current.commit).not.toHaveBeenCalledWith(
      types.SET_NOTIFICATIONS_UNREAD_COUNT,
      expect.anything()
    );
    expect(current.commit).toHaveBeenLastCalledWith(
      types.SET_NOTIFICATIONS_UI_FLAG,
      { isUpdating: false }
    );
  });

  it('preserves the legacy swallowed read failure unless strict acknowledgement was explicitly requested', async () => {
    const current = context();
    NotificationsAPI.read.mockRejectedValue(
      new Error('SYNTHETIC legacy read failure')
    );
    const { requireSuccess, ...legacy } = input;
    await expect(actions.read(current, legacy)).resolves.toBeUndefined();
    expect(requireSuccess).toBe(true);
    expect(current.commit).not.toHaveBeenCalledWith(
      types.READ_NOTIFICATION,
      expect.anything()
    );
    expect(current.commit).toHaveBeenLastCalledWith(
      types.SET_NOTIFICATIONS_UI_FLAG,
      { isUpdating: false }
    );
  });

  it('preserves the legacy successful action return value', async () => {
    const current = context();
    NotificationsAPI.read.mockResolvedValue({ status: 200 });
    await expect(
      actions.read(current, { ...input, requireSuccess: false })
    ).resolves.toBeUndefined();
    expect(current.commit).toHaveBeenCalledWith(types.READ_NOTIFICATION, {
      id: 9,
      read_at: expect.any(Date),
    });
  });

  it.each(['account', 'user', 'revision'])(
    'discards a completed strict read after the current %s changed',
    async change => {
      const current = context();
      let finish;
      NotificationsAPI.read.mockImplementation(
        () =>
          new Promise(resolve => {
            finish = resolve;
          })
      );
      const pending = actions.read(current, input);
      if (change === 'account') current.rootGetters.getCurrentAccountId = 2;
      if (change === 'user') current.rootGetters.getCurrentUserID = 8;
      if (change === 'revision') current.state.accessVersion += 1;
      finish({ status: 200 });
      await expect(pending).resolves.toBe(false);
      expect(current.commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: true }],
      ]);
    }
  );

  it('does not clear a new profile UI state when the previous strict request fails late', async () => {
    const current = context();
    let fail;
    NotificationsAPI.read.mockImplementation(
      () =>
        new Promise((resolve, reject) => {
          fail = reject;
        })
    );
    const pending = actions.read(current, input);
    current.rootGetters.getCurrentUserID = 8;
    fail(new Error('SYNTHETIC old profile response'));
    await expect(pending).resolves.toBe(false);
    expect(current.commit.mock.calls).toEqual([
      [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: true }],
    ]);
  });
});
