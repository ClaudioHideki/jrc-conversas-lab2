import { shallowMount } from '@vue/test-utils';
import { reactive } from 'vue';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { useAlert } from 'dashboard/composables';
import NotificationsView from './NotificationsView.vue';

vi.mock('dashboard/composables', () => ({
  useTrack: vi.fn(),
  useAlert: vi.fn(),
}));
vi.mock('./NotificationTable.vue', () => ({
  default: { name: 'NotificationTable', template: '<div />' },
}));
vi.mock('dashboard/components/widgets/TableFooter.vue', () => ({
  default: { name: 'TableFooter', template: '<div />' },
}));

const source = {
  id: 9,
  account_id: 1,
  notification_type: 'contact_center_ending_action',
  primary_actor_type: 'JrcContactCenter::EndingDestinationExecution',
  primary_actor_id: 12,
  primary_actor: { id: 12, account_id: 1, meta: {} },
  meta: {
    origin: 'native_ending_action',
    ending_target: { kind: 'project_task', id: '19', project_id: '7' },
  },
};
const wrappers = [];
const mount = read => {
  const getters = reactive({
    getCurrentAccountId: 1,
    getCurrentUserID: 7,
    'notifications/getMeta': { unreadCount: 2, currentPage: 1, count: 1 },
    'notifications/getNotifications': [source],
    'notifications/getUIFlags': { isFetching: false, isUpdating: false },
  });
  const dispatch = vi.fn(name =>
    name === 'notifications/read' ? read() : Promise.resolve()
  );
  const push = vi.fn();
  const wrapper = shallowMount(NotificationsView, {
    global: {
      mocks: {
        $store: { dispatch, getters },
        $router: { push },
        $route: { path: '/app/accounts/1/notifications' },
        $t: key => key,
      },
    },
  });
  wrappers.push(wrapper);
  return { wrapper, getters, dispatch, push };
};

describe('existing inbox view with an independent native ending notice', () => {
  afterEach(() => {
    wrappers.splice(0).forEach(wrapper => wrapper.unmount());
    vi.clearAllMocks();
  });

  it('awaits explicit native read success before selecting the unchanged native destination route', async () => {
    let finish;
    const current = mount(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const pending = current.wrapper.vm.openEndingNotification(source);
    expect(current.push).not.toHaveBeenCalled();
    expect(current.dispatch).toHaveBeenCalledWith(
      'notifications/read',
      expect.objectContaining({ id: 9, requireSuccess: true })
    );
    finish(true);
    await pending;
    expect(current.push).toHaveBeenCalledTimes(1);
    expect(current.push).toHaveBeenCalledWith({
      name: 'jrc_projects_detail',
      params: { accountId: '1', projectId: '7' },
      query: { tab: 'board', taskId: '19' },
    });
  });

  it('preserves the current view and shows only the translated generic failure after a refused read', async () => {
    const current = mount(() =>
      Promise.reject(new Error('SYNTHETIC private API error'))
    );
    await current.wrapper.vm.openEndingNotification(source);
    expect(current.push).not.toHaveBeenCalled();
    expect(useAlert).toHaveBeenCalledTimes(1);
    expect(useAlert).toHaveBeenCalledWith(
      'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.NOTIFICATION_OPEN_FAILED'
    );
  });

  it.each(['getCurrentAccountId', 'getCurrentUserID'])(
    'discards navigation after %s changes during the native read',
    async key => {
      let finish;
      const current = mount(
        () =>
          new Promise(resolve => {
            finish = resolve;
          })
      );
      const pending = current.wrapper.vm.openEndingNotification(source);
      current.getters[key] += 1;
      finish(true);
      await pending;
      expect(current.push).not.toHaveBeenCalled();
      expect(useAlert).not.toHaveBeenCalled();
    }
  );

  it('does not navigate when the strict native store discarded a stale acknowledgement', async () => {
    const current = mount(() => Promise.resolve(false));
    await current.wrapper.vm.openEndingNotification(source);
    expect(current.push).not.toHaveBeenCalled();
    expect(useAlert).not.toHaveBeenCalled();
  });

  it('rejects a foreign-account notification before reading or selecting any route', async () => {
    const current = mount(() => Promise.resolve(true));
    await current.wrapper.vm.openEndingNotification({
      ...source,
      account_id: 2,
    });
    expect(current.dispatch).not.toHaveBeenCalledWith(
      'notifications/read',
      expect.anything()
    );
    expect(current.push).not.toHaveBeenCalled();
    expect(useAlert).not.toHaveBeenCalled();
  });
});
