import { mount, flushPromises } from '@vue/test-utils';
import { createStore } from 'vuex';
import { createPinia } from 'pinia';
import InboxList from '../InboxList.vue';
import ConversationAPI from 'dashboard/api/conversations';
import { routes as webphoneRoutes } from '../../webphone/routes';

vi.mock('vue-router', async importOriginal => ({
  ...(await importOriginal()),
  onBeforeRouteLeave: vi.fn(),
  onBeforeRouteUpdate: vi.fn(),
  useRoute: () => ({
    query: { channel: 'whatsapp' },
    params: { accountId: '1' },
  }),
  useRouter: () => ({
    replace: vi.fn(),
    push: vi.fn(),
    resolve: target => webphoneRoutes.find(row => row.name === target.name),
  }),
}));
vi.mock('dashboard/api/conversations', () => ({
  default: {
    sharedContext: vi.fn(),
  },
}));
vi.mock(
  'dashboard/components/widgets/conversation/ConversationCard.vue',
  () => ({
    default: {
      props: ['chat'],
      template: '<div data-test="conversation">{{ chat.id }}</div>',
    },
  })
);

describe('InboxList channel pagination', () => {
  it.each([0, 2])(
    'keeps subsequent pages reachable with only %s WhatsApp matches',
    async matches => {
      const sharedScope = {
        enabled: false,
        inbox_ids: [],
        member_inbox_ids: [1, 2],
      };
      ConversationAPI.sharedContext.mockResolvedValue({
        data: { meta: { shared_scope: sharedScope } },
      });
      const inboxes = [
        { id: 1, channel_type: 'Channel::Whatsapp' },
        { id: 2, channel_type: 'Channel::Email' },
      ];
      const store = createStore({
        state: {
          rows: Array.from({ length: 25 }, (_, index) => ({
            id: index + 1,
            inbox_id: index < matches ? 1 : 2,
            meta: { assignee: { id: 1 } },
          })),
          ended: false,
        },
        getters: {
          getCurrentUser: () => ({
            id: 1,
            accounts: [{ id: 1, permissions: ['administrator'] }],
          }),
          getCurrentRole: () => 'administrator',
          getCurrentCustomRoleId: () => null,
          'accounts/isFeatureEnabledonAccount': () => () => false,
          'inboxes/getAllInboxes': () => inboxes,
          'inboxes/getInboxById': () => id =>
            inboxes.find(inbox => inbox.id === id),
          getAllStatusChats: state => () => state.rows,
          getChatListLoadingStatus: () => false,
          getChatListErrorStatus: () => false,
          'conversationPage/getHasEndReached': state => () => state.ended,
        },
      });
      const dispatch = vi
        .spyOn(store, 'dispatch')
        .mockImplementation(action =>
          Promise.resolve(
            action === 'fetchAllConversations'
              ? { meta: { shared_scope: sharedScope } }
              : undefined
          )
        );
      const wrapper = mount(InboxList, {
        global: {
          plugins: [store, createPinia()],
          stubs: {
            Dialog: { methods: { open() {}, close() {} }, template: '<div />' },
            RouterLink: { template: '<a><slot /></a>' },
            RouterView: true,
            Spinner: true,
          },
        },
      });
      await flushPromises();
      expect(wrapper.findAll('[data-test="conversation"]')).toHaveLength(
        matches
      );
      const loadMore = wrapper
        .findAll('button')
        .find(button => button.text() === 'Carregar mais atendimentos');
      expect(loadMore).toBeDefined();
      await loadMore.trigger('click');
      expect(dispatch).toHaveBeenCalledWith(
        'updateChatListFilters',
        expect.objectContaining({ page: 2 })
      );
      store.state.rows.push({
        id: 26,
        inbox_id: 1,
        meta: { assignee: { id: 1 } },
      });
      await flushPromises();
      expect(wrapper.findAll('[data-test="conversation"]')).toHaveLength(
        matches + 1
      );
      store.state.ended = true;
      await flushPromises();
      expect(
        wrapper
          .findAll('button')
          .some(button => button.text() === 'Carregar mais atendimentos')
      ).toBe(false);
      wrapper.unmount();
    }
  );
});
