import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, reactive, ref } from 'vue';
import { createStore } from 'vuex';
import { createPinia } from 'pinia';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { INBOX_TYPES } from 'dashboard/helper/inbox';
import JrcContactCenterAPI from 'dashboard/api/jrcContactCenter';
import ConversationAPI from 'dashboard/api/conversations';
import conversationStore from 'dashboard/store/modules/conversations';
import InboxList from './InboxList.vue';
import { routes as webphoneRoutes } from '../webphone/routes';
import { openEmbeddedSoftphone } from '../webphone/useEmbeddedSoftphone';

const mocks = vi.hoisted(() => ({
  route: null,
  router: null,
  sip: null,
  observe: null,
}));
vi.mock('@vueuse/core', async importOriginal => ({
  ...(await importOriginal()),
  useIntersectionObserver: vi.fn((_target, callback) => {
    mocks.observe = callback;
    return { stop: vi.fn() };
  }),
}));
vi.mock('dashboard/routes/dashboard/webphone/useSipWebphone', () => ({
  useSipWebphone: () => mocks.sip,
}));
vi.mock('vue-router', async importOriginal => ({
  ...(await importOriginal()),
  useRoute: () => mocks.route,
  useRouter: () => mocks.router,
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, params) =>
      key === 'JRC_CONTACT_CENTER.INBOX_360.LABEL_COUNT' && params
        ? `${params.label} (${params.count})`
        : key,
  }),
}));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { calls: vi.fn(), context: vi.fn(), agentState: vi.fn() },
}));
vi.mock('dashboard/api/conversations', () => ({
  default: {
    sharedContext: vi.fn().mockResolvedValue({
      data: {
        meta: {
          shared_scope: {
            enabled: false,
            inbox_ids: [],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    }),
  },
}));
enableAutoUnmount(afterEach);

const ConversationPanel = defineComponent({
  setup: () => ({ account: mocks.route.params.accountId }),
  template: '<div data-testid="conversation-panel">{{ account }}</div>',
});
const call = {
  id: 7,
  ani: '+550000000001',
  direction: 'inbound',
  status: 'connected',
};
let store;

const mountInbox = () =>
  mount(InboxList, {
    global: {
      plugins: [store, createPinia()],
      stubs: {
        Dialog: { methods: { open() {}, close() {} }, template: '<div />' },
        RouterLink: {
          name: 'RouterLink',
          props: ['to'],
          template: '<a><slot /></a>',
        },
        RouterView: ConversationPanel,
        Spinner: { template: '<div data-testid="loading" />' },
        ConversationCard: {
          props: ['chat'],
          template: '<div data-testid="conversation">{{ chat.id }}</div>',
        },
        CallWorkspace: {
          props: ['accountId', 'callId', 'context'],
          template:
            '<div data-testid="call-workspace">{{ accountId }}:{{ callId }}</div>',
        },
      },
    },
  });

describe('omnichannel inbox', () => {
  it('reloads every previously loaded page from the current authorization after a reconnect', async () => {
    store.state.filters = { inboxId: 99, teamId: 12, labels: ['other-view'] };
    mocks.route.params = { accountId: '1', type: 'conversation', id: '701' };
    mocks.route.query = { assignee: 'me', channel: 'whatsapp', status: 'all' };
    const row = id => ({
      id,
      inbox_id: 11,
      status: 'resolved',
      meta: { assignee: { id: 5 } },
    });
    const requests = [];
    let authorizedIds = [701, 702, 703];
    store.subscribeAction(({ type }, state) => {
      if (type === 'fetchAllConversations') {
        requests.push({ ...state.filters });
        state.conversationPayload = authorizedIds
          .slice(0, 2 * state.filters.page)
          .map(row);
      }
    });
    const wrapper = mountInbox();
    const visibleIds = () =>
      wrapper.findAll('[data-testid="conversation"]').map(item => item.text());
    await flushPromises();
    wrapper.findComponent({ name: 'HoyaInboxWorkspace' }).vm.$emit('loadMore');
    await flushPromises();
    expect(visibleIds()).toEqual(['701', '702', '703']);

    let resolveScope;
    ConversationAPI.sharedContext.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveScope = resolve;
        })
    );
    authorizedIds = [701, 704, 705];
    const state = store.state.conversations;
    conversationStore.actions.revokeConversationAccess({
      state,
      commit: (type, payload) =>
        conversationStore.mutations[type](state, payload),
      dispatch: vi.fn(),
    });
    await flushPromises();
    expect(visibleIds()).toEqual([]);
    resolveScope({
      data: { meta: { shared_scope: store.state.sharedScopeResult } },
    });
    await flushPromises();
    expect(visibleIds()).toEqual(['701', '704', '705']);
    expect(requests.map(request => request.page)).toEqual([1, 2, 1, 2]);
    requests.forEach(request => {
      expect(request).not.toHaveProperty('inboxId');
      expect(request).not.toHaveProperty('teamId');
      expect(request).not.toHaveProperty('labels');
    });
    expect(store.state.filters).toMatchObject({
      assigneeType: 'me',
      status: 'all',
      inboxScope: 'member',
    });
    expect(mocks.route.params.id).toBe('701');
    expect(mocks.route.query.channel).toBe('whatsapp');
  });

  it('discards an old sharing grant when the account changes during a reconnect', async () => {
    mocks.route.query.assignee = 'me';
    const wrapper = mountInbox();
    await flushPromises();
    let resolveOldScope;
    ConversationAPI.sharedContext.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveOldScope = resolve;
        })
    );
    store.state.conversations.accessVersion += 1;
    await flushPromises();
    mocks.route.params.accountId = '2';
    store.state.conversationPayload = [
      { id: 881, inbox_id: 11, meta: { assignee: { id: 99 } } },
      { id: 882, inbox_id: 11, meta: { assignee: { id: 5 } } },
    ];
    await flushPromises();
    resolveOldScope({
      data: {
        meta: {
          shared_scope: {
            enabled: true,
            inbox_ids: [11],
            member_inbox_ids: [11],
          },
        },
      },
    });
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['882']);
    expect(ConversationAPI.sharedContext).toHaveBeenCalledWith(2, 'member');
  });

  it('uses the signed-in members Broker scope to show colleague and bot rows even when live routing is unavailable', async () => {
    const scope = {
      enabled: false,
      inbox_ids: [],
      member_inbox_ids: [11],
      broker_member_inbox_ids: [11, 12],
      historical_inbox_ids: [11],
      historical_proof_revisions: { 11: 'a'.repeat(64) },
      historical_conversation_ids: [901],
    };
    ConversationAPI.sharedContext.mockResolvedValue({
      data: { meta: { shared_scope: scope } },
    });
    store.state.sharedScopeResult = scope;
    store.state.conversationPayload = [
      {
        id: 900,
        inbox_id: 11,
        status: 'open',
        meta: { assignee: { id: 99 }, assignee_type: 'User' },
      },
      {
        id: 901,
        inbox_id: 11,
        status: 'resolved',
        additional_attributes: { jrc_broker_historical: true },
        meta: { assignee: { id: 20 }, assignee_type: 'AgentBot' },
      },
      { id: 902, inbox_id: 12, status: 'open', meta: {} },
      {
        id: 903,
        inbox_id: 11,
        status: 'resolved',
        additional_attributes: { jrc_broker_historical: true },
        meta: {},
      },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(
      wrapper
        .findAll('[data-testid="conversation"]')
        .map(row => row.text())
        .sort()
    ).toEqual(['900', '901']);
  });

  it('shows only server-proven resolved history while remote live routing is unavailable', async () => {
    const scope = {
      enabled: false,
      inbox_ids: [],
      member_inbox_ids: [11],
      historical_inbox_ids: [11],
      historical_proof_revisions: { 11: 'a'.repeat(64) },
      historical_conversation_ids: [901],
    };
    ConversationAPI.sharedContext.mockResolvedValue({
      data: { meta: { shared_scope: scope } },
    });
    store.state.sharedScopeResult = scope;
    store.state.conversationPayload = [
      { id: 901, inbox_id: 11, status: 'resolved', meta: {} },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['901']);
    store.state.conversations.allConversations.push({
      id: 999,
      inbox_id: 11,
      status: 'resolved',
      meta: {},
    });
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['901']);
    store.state.conversations.allConversations[0].status = 'open';
    await flushPromises();
    expect(wrapper.findAll('[data-testid="conversation"]')).toHaveLength(0);
  });
  it('revokes cached historical rows when the server proof changes without losing unchanged pages', async () => {
    vi.useFakeTimers({ toFake: ['setInterval', 'clearInterval'] });
    try {
      const scope = {
        enabled: false,
        inbox_ids: [],
        member_inbox_ids: [11],
        historical_inbox_ids: [11],
        historical_proof_revisions: { 11: 'a'.repeat(64) },
        historical_conversation_ids: [901],
      };
      ConversationAPI.sharedContext.mockResolvedValue({
        data: { meta: { shared_scope: scope } },
      });
      store.state.sharedScopeResult = scope;
      store.state.conversationPayload = [
        { id: 901, inbox_id: 11, status: 'resolved', meta: {} },
      ];
      const wrapper = mountInbox();
      await flushPromises();
      const { historical_conversation_ids: _page, ...metadata } = scope;
      ConversationAPI.sharedContext.mockResolvedValue({
        data: { meta: { shared_scope: metadata } },
      });
      await vi.advanceTimersByTimeAsync(15000);
      await flushPromises();
      expect(
        wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
      ).toEqual(['901']);
      ConversationAPI.sharedContext.mockResolvedValue({
        data: {
          meta: {
            shared_scope: {
              ...metadata,
              historical_proof_revisions: { 11: 'b'.repeat(64) },
            },
          },
        },
      });
      await vi.advanceTimersByTimeAsync(15000);
      await flushPromises();
      expect(wrapper.findAll('[data-testid="conversation"]')).toHaveLength(0);
    } finally {
      vi.useRealTimers();
    }
  });
  it('keeps an explicit open selection in the URL when the history view is the default', async () => {
    const wrapper = mountInbox();
    await flushPromises();
    await wrapper
      .get('[data-testid="conversation-status-filter"]')
      .setValue('open');
    await flushPromises();
    expect(mocks.route.query.status).toBe('open');
    expect(store.state.filters.status).toBe('open');
  });
  it.each(['me', 'mine_or_shared'])(
    'keeps a non-member inbox out of %s after an administrator receives a realtime assignment there',
    async assignee => {
      mocks.route.query.assignee = assignee;
      store.state.currentUser.accounts[0].role = 'administrator';
      const scope = {
        enabled: true,
        inbox_ids: [11],
        member_inbox_ids: [11],
      };
      ConversationAPI.sharedContext.mockResolvedValue({
        data: { meta: { shared_scope: scope } },
      });
      store.state.sharedScopeResult = scope;
      store.state.conversationPayload = [
        { id: 901, inbox_id: 11, meta: { assignee: { id: 5 } } },
      ];
      const wrapper = mountInbox();
      await flushPromises();
      store.state.conversations.allConversations.push({
        id: 999,
        inbox_id: 12,
        meta: { assignee: { id: 5 } },
      });
      await flushPromises();
      expect(
        wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
      ).toEqual(['901']);
    }
  );
  it.each(['me', 'mine_or_shared'])(
    'shows the complete persisted personal inbox for %s with a server sharing proof',
    async assignee => {
      mocks.route.query.assignee = assignee;
      ConversationAPI.sharedContext.mockResolvedValueOnce({
        data: {
          meta: {
            shared_scope: {
              enabled: true,
              inbox_ids: [11],
              member_inbox_ids: [11, 12, 13],
            },
          },
        },
      });
      store.state.sharedScopeResult = {
        enabled: true,
        inbox_ids: [11],
        member_inbox_ids: [11, 12, 13],
      };
      store.state.conversationPayload = [
        { id: 901, inbox_id: 11, status: 'pending', meta: {} },
        {
          id: 902,
          inbox_id: 11,
          status: 'resolved',
          meta: { assignee: { id: 99 }, assignee_type: 'User' },
        },
      ];
      const wrapper = mountInbox();
      await flushPromises();
      expect(store.state.filters).toMatchObject({
        assigneeType: assignee,
        inboxScope: 'member',
        status: 'all',
      });
      expect(
        wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
      ).toEqual(['901', '902']);
    }
  );
  it('continues loading a short page while the sentinel remains visible after the action finishes before its parent', async () => {
    store.state.feature = false;
    let requests = 0;
    let resolveSecond;
    const dispatch = store.dispatch.bind(store);
    vi.spyOn(store, 'dispatch').mockImplementation((type, ...args) => {
      if (type !== 'fetchAllConversations') return dispatch(type, ...args);
      requests += 1;
      if (requests === 2) {
        store.state.loading = true;
        return new Promise(resolve => {
          resolveSecond = () => {
            store.state.loading = false;
            resolve({ meta: {} });
          };
        });
      }
      if (requests === 3) store.state.ended = true;
      return dispatch(type, ...args);
    });
    const wrapper = mountInbox();
    await flushPromises();
    mocks.observe([{ isIntersecting: true }]);
    await flushPromises();
    expect(requests).toBe(2);
    resolveSecond();
    await flushPromises();
    expect(requests).toBe(3);
    expect(wrapper.findAll('[data-channel="voice"]')).toHaveLength(1);
  });
  it('loads authorized pending conversations from a status deep link', async () => {
    mocks.route.query.status = 'pending';
    store.state.conversationPayload = [
      {
        id: 101,
        inbox_id: 11,
        status: 'pending',
        meta: { assignee: { id: 5 } },
      },
      { id: 102, inbox_id: 11, status: 'open', meta: { assignee: { id: 5 } } },
      {
        id: 103,
        inbox_id: 11,
        status: 'resolved',
        meta: { assignee: { id: 5 } },
      },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(store.state.filters.status).toBe('pending');
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['101']);
    expect(
      wrapper.get('[data-testid="conversation-status-filter"]').element.value
    ).toBe('pending');
  });

  it('includes resolved history for all statuses and labels the loaded count without calling it active work', async () => {
    mocks.route.query.status = 'all';
    store.state.conversationPayload = [
      {
        id: 101,
        inbox_id: 11,
        status: 'pending',
        meta: { assignee: { id: 5 } },
      },
      { id: 102, inbox_id: 11, status: 'open', meta: { assignee: { id: 5 } } },
      {
        id: 103,
        inbox_id: 11,
        status: 'resolved',
        meta: { assignee: { id: 5 } },
      },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(store.state.filters.status).toBe('all');
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['101', '102', '103']);
    expect(wrapper.get('[data-testid="inbox-list"] h1').text()).toContain(
      'STATUS_TITLES.ALL (3)'
    );
    expect(wrapper.get('[data-testid="inbox-list"] h1').text()).not.toContain(
      'ACTIVE_INTERACTIONS'
    );
  });

  it.each([undefined, 'invalid', ['all', 'pending']].map(value => [value]))(
    'includes all persisted statuses by default for an absent or invalid status %j',
    async status => {
      mocks.route.query.status = status;
      const wrapper = mountInbox();
      await flushPromises();
      expect(store.state.filters.status).toBe('all');
      expect(
        wrapper.get('[data-testid="conversation-status-filter"]').element.value
      ).toBe('all');
    }
  );

  it('updates status in the URL and restores the default through browser navigation', async () => {
    const wrapper = mountInbox();
    await flushPromises();
    await wrapper
      .get('[data-testid="conversation-status-filter"]')
      .setValue('pending');
    await flushPromises();
    expect(mocks.route.query.status).toBe('pending');
    expect(store.state.filters.status).toBe('pending');
    mocks.route.query.status = 'all';
    await flushPromises();
    expect(store.state.filters.status).toBe('all');
    delete mocks.route.query.status;
    await flushPromises();
    expect(store.state.filters.status).toBe('all');
  });

  it('invalidates the old status and exhausted page before awaiting fresh sharing metadata', async () => {
    const wrapper = mountInbox();
    await flushPromises();
    store.state.ended = true;
    let resolveScope;
    ConversationAPI.sharedContext.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveScope = resolve;
        })
    );
    mocks.route.query.status = 'pending';
    await flushPromises();
    expect(store.state.filters.status).toBe('pending');
    expect(store.state.ended).toBe(false);
    resolveScope({
      data: {
        meta: {
          shared_scope: {
            enabled: false,
            inbox_ids: [],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    await flushPromises();
    expect(
      wrapper.get('[data-testid="conversation-status-filter"]').element.value
    ).toBe('pending');
  });

  it('keeps realtime rows within the selected pending status', async () => {
    mocks.route.query.status = 'pending';
    store.state.conversationPayload = [
      {
        id: 101,
        inbox_id: 11,
        status: 'pending',
        meta: { assignee: { id: 5 } },
      },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['101']);
    store.state.conversations.allConversations.push({
      id: 102,
      inbox_id: 11,
      status: 'open',
      meta: { assignee: { id: 5 } },
    });
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['101']);
    store.state.conversations.allConversations[0].status = 'resolved';
    await flushPromises();
    expect(wrapper.findAll('[data-testid="conversation"]')).toHaveLength(0);
  });

  it('does not broaden assignment permissions when requesting all statuses', async () => {
    mocks.route.query.status = 'all';
    mocks.route.query.assignee = 'all';
    store.state.conversationPayload = [
      {
        id: 101,
        inbox_id: 11,
        status: 'resolved',
        meta: { assignee: { id: 5 } },
      },
      {
        id: 102,
        inbox_id: 11,
        status: 'resolved',
        meta: { assignee: { id: 99 } },
      },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(store.state.filters.assigneeType).toBe('me');
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['101']);
  });
  it('defaults an authorized ordinary member to own and shared conversations without changing their assignments', async () => {
    ConversationAPI.sharedContext.mockResolvedValueOnce({
      data: {
        meta: {
          shared_scope: {
            enabled: true,
            inbox_ids: [11],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    store.state.sharedScopeResult = {
      enabled: true,
      inbox_ids: [11],
      member_inbox_ids: [11, 12, 13],
    };
    store.state.conversationPayload = [
      {
        id: 1,
        inbox_id: 11,
        meta: { assignee: { id: 99 }, assignee_type: 'User' },
      },
      {
        id: 2,
        inbox_id: 12,
        meta: { assignee: { id: 99 }, assignee_type: 'User' },
      },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(store.state.filters.assigneeType).toBe('mine_or_shared');
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER.INBOX.ASSIGNEE.MINE_OR_SHARED'
    );
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['1']);
  });

  it('drops a previous sharing proof when the list request cannot return a fresh scope', async () => {
    ConversationAPI.sharedContext.mockResolvedValueOnce({
      data: {
        meta: {
          shared_scope: {
            enabled: true,
            inbox_ids: [11],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    const dispatch = store.dispatch;
    vi.spyOn(store, 'dispatch').mockImplementation((type, ...args) =>
      type === 'fetchAllConversations'
        ? Promise.resolve(null)
        : dispatch(type, ...args)
    );
    const wrapper = mountInbox();
    await flushPromises();
    expect(store.state.filters.assigneeType).toBe('me');
    expect(wrapper.text()).not.toContain(
      'JRC_CONTACT_CENTER.INBOX.ASSIGNEE.MINE_OR_SHARED'
    );
  });

  it('keeps already authorized conversations visible while refreshing an unchanged sharing scope', async () => {
    vi.useFakeTimers({ toFake: ['setInterval', 'clearInterval'] });
    try {
      ConversationAPI.sharedContext.mockResolvedValueOnce({
        data: {
          meta: {
            shared_scope: {
              enabled: true,
              inbox_ids: [11],
              member_inbox_ids: [11, 12, 13],
            },
          },
        },
      });
      store.state.sharedScopeResult = {
        enabled: true,
        inbox_ids: [11],
        member_inbox_ids: [11, 12, 13],
      };
      store.state.conversationPayload = [
        {
          id: 999,
          inbox_id: 11,
          meta: { assignee: { id: 99 }, assignee_type: 'User' },
        },
      ];
      const wrapper = mountInbox();
      await flushPromises();
      let resolveScope;
      ConversationAPI.sharedContext.mockImplementationOnce(
        () =>
          new Promise(resolve => {
            resolveScope = resolve;
          })
      );
      await vi.advanceTimersByTimeAsync(15000);
      await flushPromises();
      expect(
        wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
      ).toContain('999');
      resolveScope({
        data: {
          meta: {
            shared_scope: {
              enabled: true,
              inbox_ids: [11],
              member_inbox_ids: [11, 12, 13],
            },
          },
        },
      });
      await flushPromises();
      expect(
        wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
      ).toContain('999');
    } finally {
      vi.useRealTimers();
    }
  });

  it('requires fresh sharing proof after an existing conversation changes assignment', async () => {
    ConversationAPI.sharedContext.mockResolvedValueOnce({
      data: {
        meta: {
          shared_scope: {
            enabled: true,
            inbox_ids: [11],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    store.state.sharedScopeResult = {
      enabled: true,
      inbox_ids: [11],
      member_inbox_ids: [11, 12, 13],
    };
    store.state.conversationPayload = [
      {
        id: 999,
        inbox_id: 11,
        meta: { assignee: { id: 99 }, assignee_type: 'User' },
      },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toContain('999');
    let resolveScope;
    ConversationAPI.sharedContext.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveScope = resolve;
        })
    );
    store.state.conversations.allConversations[0].meta.assignee.id = 98;
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).not.toContain('999');
    resolveScope({
      data: {
        meta: {
          shared_scope: {
            enabled: true,
            inbox_ids: [11],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toContain('999');
  });

  it('fails closed after a periodic sharing lookup fails', async () => {
    vi.useFakeTimers({ toFake: ['setInterval', 'clearInterval'] });
    try {
      ConversationAPI.sharedContext.mockResolvedValueOnce({
        data: {
          meta: {
            shared_scope: {
              enabled: true,
              inbox_ids: [11],
              member_inbox_ids: [11, 12, 13],
            },
          },
        },
      });
      store.state.sharedScopeResult = {
        enabled: true,
        inbox_ids: [11],
        member_inbox_ids: [11, 12, 13],
      };
      store.state.conversationPayload = [
        {
          id: 999,
          inbox_id: 11,
          meta: { assignee: { id: 99 }, assignee_type: 'User' },
        },
      ];
      const wrapper = mountInbox();
      await flushPromises();
      ConversationAPI.sharedContext.mockRejectedValueOnce(
        new Error('unavailable')
      );
      await vi.advanceTimersByTimeAsync(15000);
      await flushPromises();
      expect(
        wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
      ).not.toContain('999');
    } finally {
      vi.useRealTimers();
    }
  });

  it('revalidates sharing before showing an incoming realtime conversation from a previous sharing proof', async () => {
    ConversationAPI.sharedContext.mockResolvedValueOnce({
      data: {
        meta: {
          shared_scope: {
            enabled: true,
            inbox_ids: [11],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    store.state.sharedScopeResult = {
      enabled: true,
      inbox_ids: [11],
      member_inbox_ids: [11, 12, 13],
    };
    const wrapper = mountInbox();
    await flushPromises();
    let resolveScope;
    ConversationAPI.sharedContext.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveScope = resolve;
        })
    );
    store.state.conversations.allConversations.push({
      id: 999,
      inbox_id: 11,
      meta: { assignee: { id: 99 }, assignee_type: 'User' },
    });
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).not.toContain('999');
    expect(resolveScope).toBeTypeOf('function');
    resolveScope({
      data: {
        meta: {
          shared_scope: {
            enabled: true,
            inbox_ids: [],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).not.toContain('999');
  });

  it('refreshes the routing proof while visible even when a remote automation change sends no local event', async () => {
    vi.useFakeTimers({ toFake: ['setInterval', 'clearInterval'] });
    try {
      ConversationAPI.sharedContext.mockResolvedValueOnce({
        data: {
          meta: {
            shared_scope: {
              enabled: true,
              inbox_ids: [11],
              member_inbox_ids: [11, 12, 13],
            },
          },
        },
      });
      store.state.sharedScopeResult = {
        enabled: true,
        inbox_ids: [11],
        member_inbox_ids: [11, 12, 13],
      };
      store.state.conversationPayload = [
        {
          id: 999,
          inbox_id: 11,
          meta: { assignee: { id: 99 }, assignee_type: 'User' },
        },
      ];
      const wrapper = mountInbox();
      await flushPromises();
      expect(
        wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
      ).toContain('999');
      ConversationAPI.sharedContext.mockResolvedValueOnce({
        data: {
          meta: {
            shared_scope: {
              enabled: true,
              inbox_ids: [],
              member_inbox_ids: [11, 12, 13],
            },
          },
        },
      });
      await vi.advanceTimersByTimeAsync(15000);
      await flushPromises();
      expect(
        wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
      ).not.toContain('999');
      wrapper.unmount();
    } finally {
      vi.useRealTimers();
    }
  });

  it('excludes a removed inbox immediately even if an in-flight scope response still lists it', async () => {
    ConversationAPI.sharedContext.mockResolvedValueOnce({
      data: {
        meta: {
          shared_scope: {
            enabled: true,
            inbox_ids: [11],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    store.state.sharedScopeResult = {
      enabled: true,
      inbox_ids: [11],
      member_inbox_ids: [11, 12, 13],
    };
    store.state.conversationPayload = [
      {
        id: 999,
        inbox_id: 11,
        meta: { assignee: { id: 99 }, assignee_type: 'User' },
      },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    let resolveScope;
    ConversationAPI.sharedContext.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveScope = resolve;
        })
    );
    store.state.inboxes = store.state.inboxes.filter(inbox => inbox.id !== 11);
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).not.toContain('999');
    resolveScope({
      data: {
        meta: {
          shared_scope: {
            enabled: true,
            inbox_ids: [11],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).not.toContain('999');
  });
  it('keeps Voice and the central dialer for an authorized SIP extension when Contact Center is off', async () => {
    store.state.feature = false;
    const wrapper = mountInbox();
    await flushPromises();
    expect(wrapper.find('[data-channel="voice"]').exists()).toBe(true);
    expect(
      wrapper.findAll('[data-channel]')[0].attributes('data-channel')
    ).toBe('voice');
    expect(openEmbeddedSoftphone(1, '1411')).toBe(true);
    await flushPromises();
    expect(wrapper.get('[data-central-voice]').isVisible()).toBe(true);
    expect(wrapper.get('[data-central-dialer] input').element.value).toBe(
      '1411'
    );
    expect(mocks.sip.call).not.toHaveBeenCalled();
    expect(JrcContactCenterAPI.calls).not.toHaveBeenCalled();
    expect(JrcContactCenterAPI.context).not.toHaveBeenCalled();
    expect(JrcContactCenterAPI.agentState).not.toHaveBeenCalled();
  });
  it('does not expose SIP presentation to an Account member without the existing webphone permission', async () => {
    store.state.feature = false;
    store.state.currentUser.accounts[0].permissions = ['contact_manage'];
    const wrapper = mountInbox();
    await flushPromises();
    expect(wrapper.find('[data-channel="voice"]').exists()).toBe(false);
    expect(openEmbeddedSoftphone(1)).toBe(false);
    expect(wrapper.find('[data-inbox-softphone]').exists()).toBe(false);
    expect(JrcContactCenterAPI.context).not.toHaveBeenCalled();
  });
  it('uses the HOYA workspace without enabling Call Center or requesting voice data', async () => {
    store.state.feature = false;
    const wrapper = mountInbox();
    await flushPromises();
    expect(wrapper.find('[data-testid="hoya-inbox-workspace"]').exists()).toBe(
      true
    );
    expect(wrapper.find('[data-testid="customer-column"]').exists()).toBe(true);
    expect(JrcContactCenterAPI.calls).not.toHaveBeenCalled();
    expect(JrcContactCenterAPI.context).not.toHaveBeenCalled();
    expect(JrcContactCenterAPI.agentState).not.toHaveBeenCalled();
  });
  beforeEach(() => {
    ConversationAPI.sharedContext.mockReset().mockResolvedValue({
      data: {
        meta: {
          shared_scope: {
            enabled: false,
            inbox_ids: [],
            member_inbox_ids: [11, 12, 13],
          },
        },
      },
    });
    mocks.sip = Object.fromEntries(
      Object.entries({
        accountId: 1,
        callId: '',
        incoming: false,
        hasCall: false,
        established: false,
        held: false,
        muted: false,
        holdPending: false,
        transferring: false,
        errorMessage: '',
        credential: { extension: '1410' },
        remoteNumber: '',
        duration: '',
        destination: '',
        sessionState: '',
        configured: true,
        registered: true,
        extensionEnabled: true,
        connecting: false,
      }).map(([key, value]) => [key, ref(value)])
    );
    [
      'call',
      'answer',
      'reject',
      'hangup',
      'setMuted',
      'setHold',
      'pressKey',
    ].forEach(key => {
      mocks.sip[key] = vi.fn();
    });
    mocks.route = reactive({ params: { accountId: '1' }, query: {} });
    mocks.router = {
      replace: vi.fn(async target => {
        mocks.route.query = target.query;
        mocks.route.params = target.params;
      }),
      push: vi.fn(),
      resolve: vi.fn(target =>
        webphoneRoutes.find(row => row.name === target.name)
      ),
    };
    store = createStore({
      state: () => ({
        currentUser: {
          id: 5,
          accounts: [
            {
              id: 1,
              role: 'agent',
              custom_role_id: null,
              permissions: ['agent'],
            },
            {
              id: 2,
              role: 'agent',
              custom_role_id: null,
              permissions: ['agent'],
            },
          ],
        },
        feature: true,
        inboxes: [
          { id: 11, channel_type: INBOX_TYPES.WHATSAPP },
          { id: 12, channel_type: INBOX_TYPES.EMAIL },
          { id: 13, channel_type: INBOX_TYPES.INSTAGRAM },
        ],
        conversations: { accessVersion: 0, allConversations: [] },
        conversationError: false,
        loading: false,
        ended: false,
        conversationPayload: [],
        sharedScopeResult: {
          enabled: false,
          inbox_ids: [],
          member_inbox_ids: [11, 12, 13],
        },
        filters: {},
      }),
      getters: {
        'conversationPage/getHasEndReached': state => () => state.ended,
        getSelectedChat: () => ({}),
        getCurrentUser: state => state.currentUser,
        getCurrentRole: state =>
          state.currentUser.accounts.find(
            a => a.id === Number(mocks.route.params.accountId)
          ).role,
        getCurrentCustomRoleId: state =>
          state.currentUser.accounts.find(
            a => a.id === Number(mocks.route.params.accountId)
          ).custom_role_id,
        'inboxes/getAllInboxes': state => state.inboxes,
        'inboxes/getInboxById': state => id =>
          state.inboxes.find(inbox => inbox.id === id),
        'accounts/isFeatureEnabledonAccount': state => () => state.feature,
        getAllStatusChats: state => filters =>
          state.conversations.allConversations.filter(
            conversation =>
              !conversation.status ||
              !filters.status ||
              filters.status === 'all' ||
              filters.status === conversation.status
          ),
        getChatListLoadingStatus: state => state.loading,
        getChatListErrorStatus: state => state.conversationError,
      },
      actions: {
        'inboxes/get': vi.fn(),
        'conversationPage/reset': ({ state }) => {
          state.ended = false;
        },
        clearSelectedState: vi.fn(),
        emptyAllConversations: ({ state }) => {
          state.conversations.allConversations = [];
        },
        setChatListFilters: ({ state }, filters) => {
          state.filters = filters;
        },
        updateChatListFilters: ({ state }, filters) => {
          state.filters = { ...state.filters, ...filters };
        },
        fetchAllConversations: ({ state }) => {
          state.conversationError = false;
          state.conversations.allConversations = [...state.conversationPayload];
          return { meta: { shared_scope: state.sharedScopeResult } };
        },
      },
    });
    JrcContactCenterAPI.calls.mockResolvedValue({ data: { items: [call] } });
    JrcContactCenterAPI.agentState.mockResolvedValue({
      data: { item: { state: 'available' } },
    });
    JrcContactCenterAPI.context.mockResolvedValue({
      data: { capabilities: { operate: true } },
    });
  });

  it.each([false, true])(
    'requires an explicit retry after a conversation error with Contact Center enabled=%s',
    async feature => {
      store.state.feature = feature;
      const dispatch = vi.spyOn(store, 'dispatch');
      const wrapper = mountInbox();
      await flushPromises();
      dispatch.mockClear();
      store.state.conversationError = true;
      await flushPromises();
      expect(wrapper.get('[role="alert"]').text()).toContain(
        'CHAT_LIST.LOAD_ERROR'
      );
      expect(wrapper.text()).not.toContain('Carregar mais atendimentos');
      expect(dispatch).not.toHaveBeenCalledWith('fetchAllConversations');
      const retry = wrapper
        .findAll('button')
        .find(button => button.text() === 'CHAT_LIST.RETRY');
      expect(retry).toBeDefined();
      await retry.trigger('click');
      await flushPromises();
      expect(dispatch).toHaveBeenCalledWith('fetchAllConversations');
      expect(store.state.filters).toEqual(
        expect.objectContaining({ page: 1, assigneeType: 'me' })
      );
      expect(store.state.conversationError).toBe(false);
      expect(wrapper.find('[role="alert"]').exists()).toBe(false);
    }
  );

  it('defaults ordinary agents to mine and rejects an all-assignees URL', async () => {
    mocks.route.query.assignee = 'all';
    const wrapper = mountInbox();
    await flushPromises();
    expect(store.state.filters.assigneeType).toBe('me');
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.INBOX.ASSIGNEE.ME');
    expect(wrapper.text()).not.toContain(
      'JRC_CONTACT_CENTER.INBOX.ASSIGNEE.ALL'
    );
    expect(wrapper.text()).not.toContain(
      'JRC_CONTACT_CENTER.INBOX.ASSIGNEE.UNASSIGNED'
    );
    expect(JrcContactCenterAPI.calls).toHaveBeenLastCalledWith(
      1,
      expect.objectContaining({ assignee_type: 'me' })
    );
  });

  it('does not elevate a participating-only custom role', async () => {
    store.state.currentUser.accounts[0].custom_role_id = 4;
    store.state.currentUser.accounts[0].permissions = [
      'jrc_contact_center_view',
      'conversation_participating_manage',
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(wrapper.text()).not.toContain(
      'JRC_CONTACT_CENTER.INBOX.ASSIGNEE.ALL'
    );
  });

  it('refetches authorized filters when the URL changes and when navigating back', async () => {
    store.state.currentUser.accounts[0].role = 'administrator';
    store.state.currentUser.accounts[0].permissions = ['administrator'];
    const wrapper = mountInbox();
    await flushPromises();
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER.INBOX.ASSIGNEE.UNASSIGNED'
    );
    mocks.route.query.assignee = 'all';
    await flushPromises();
    expect(store.state.filters.assigneeType).toBe('all');
    expect(JrcContactCenterAPI.calls).toHaveBeenLastCalledWith(
      1,
      expect.objectContaining({ assignee_type: 'all' })
    );
    mocks.route.query.assignee = 'me';
    await flushPromises();
    expect(JrcContactCenterAPI.calls).toHaveBeenLastCalledWith(
      1,
      expect.objectContaining({ assignee_type: 'me' })
    );
  });

  it('offers configured messaging and social channels alongside voice', async () => {
    store.state.conversationPayload = [
      { id: 101, inbox_id: 11, meta: { assignee: { id: 5 } } },
      { id: 102, inbox_id: 12, meta: { assignee: { id: 5 } } },
      { id: 103, inbox_id: 13, meta: { assignee: { id: 5 } } },
      { id: 104, inbox_id: 11, meta: { assignee: { id: 9 } } },
      { id: 105, inbox_id: 11, meta: {} },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.INBOX.CHANNELS.VOICE');
    expect(wrapper.text()).toContain('WhatsApp');
    expect(wrapper.text()).toContain('E-mail');
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER.INBOX.CHANNELS.SOCIAL'
    );
    expect(wrapper.text()).toContain(call.ani);
    await wrapper
      .get('select[aria-label="JRC_CONTACT_CENTER.INBOX.CHANNEL_FILTER_LABEL"]')
      .setValue('whatsapp');
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['101']);
    expect(wrapper.text()).not.toContain(call.ani);
    await wrapper
      .get('select[aria-label="JRC_CONTACT_CENTER.INBOX.CHANNEL_FILTER_LABEL"]')
      .setValue('social');
    await flushPromises();
    expect(
      wrapper.findAll('[data-testid="conversation"]').map(row => row.text())
    ).toEqual(['103']);
  });

  it('opens voice in the existing account-scoped inbox route', async () => {
    const wrapper = mountInbox();
    await flushPromises();
    await wrapper
      .findAll('button')
      .find(b => b.text().includes(call.ani))
      .trigger('click');
    expect(mocks.router.push).toHaveBeenCalledWith(
      expect.objectContaining({
        name: 'inbox_view_conversation',
        params: { accountId: '1', type: 'call', id: 7 },
      })
    );
    mocks.route.params.type = 'call';
    mocks.route.params.id = '7';
    await flushPromises();
    expect(wrapper.get('[data-testid="call-workspace"]').text()).toBe('1:7');
    const toggle = wrapper.get(
      'button[aria-label="JRC_CONTACT_CENTER.INBOX_360.TOGGLE_LIST"]'
    );
    await toggle.trigger('click');
    expect(toggle.attributes('aria-expanded')).toBe('true');
    expect(wrapper.get('[data-testid="call-workspace"]').text()).toBe('1:7');
    expect(mocks.route.params.accountId).toBe('1');
    expect(mocks.route.query).toEqual({});
  });

  it('discards voice and conversation view state from the previous account', async () => {
    let resolveOld;
    JrcContactCenterAPI.calls.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveOld = resolve;
        })
    );
    const wrapper = mountInbox();
    await flushPromises();
    expect(wrapper.get('[data-testid="conversation-panel"]').text()).toBe('1');
    mocks.route.params.accountId = '2';
    JrcContactCenterAPI.calls.mockResolvedValue({
      data: { items: [{ ...call, id: 8, ani: '+550000000002' }] },
    });
    await flushPromises();
    resolveOld({ data: { items: [call] } });
    await flushPromises();
    expect(wrapper.text()).toContain('+550000000002');
    expect(wrapper.text()).not.toContain(call.ani);
    expect(wrapper.get('[data-testid="conversation-panel"]').text()).toBe('2');
  });

  it('discards an old all-assignees voice response after returning to mine', async () => {
    store.state.currentUser.accounts[0].role = 'administrator';
    store.state.currentUser.accounts[0].permissions = ['administrator'];
    mocks.route.query.assignee = 'all';
    let resolveOld;
    JrcContactCenterAPI.calls.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveOld = resolve;
        })
    );
    const wrapper = mountInbox();
    await flushPromises();
    mocks.route.query.assignee = 'me';
    await flushPromises();
    resolveOld({ data: { items: [{ ...call, ani: 'PEER-CALL' }] } });
    await flushPromises();
    expect(wrapper.text()).toContain(call.ani);
    expect(wrapper.text()).not.toContain('PEER-CALL');
  });

  it('keeps Contact Center records unavailable while allowing the independently authorized SIP presentation', async () => {
    store.state.feature = false;
    const wrapper = mountInbox();
    await flushPromises();
    expect(JrcContactCenterAPI.calls).not.toHaveBeenCalled();
    expect(JrcContactCenterAPI.context).not.toHaveBeenCalled();
    expect(wrapper.text()).not.toContain(call.ani);
    expect(wrapper.find('[data-channel="voice"]').exists()).toBe(true);
    expect(wrapper.find('[data-testid="call-workspace"]').exists()).toBe(false);
  });

  it('clears Contact Center records when its feature is removed without removing authorized SIP presentation', async () => {
    store.state.feature = false;
    const wrapper = mountInbox();
    await flushPromises();
    expect(JrcContactCenterAPI.calls).not.toHaveBeenCalled();

    store.state.feature = true;
    await flushPromises();
    expect(JrcContactCenterAPI.calls).toHaveBeenCalledWith(1, {
      limit: 50,
      assignee_type: 'me',
    });
    expect(wrapper.text()).toContain(call.ani);

    store.state.feature = false;
    await flushPromises();
    expect(wrapper.text()).not.toContain(call.ani);
    expect(wrapper.find('[data-channel="voice"]').exists()).toBe(true);
    expect(wrapper.find('[data-testid="call-workspace"]').exists()).toBe(false);
  });

  it('shows an error instead of an endless voice workspace spinner', async () => {
    mocks.route.params = { accountId: '1', type: 'call', id: '7' };
    mocks.route.query.channel = 'voice';
    JrcContactCenterAPI.calls.mockRejectedValueOnce(new Error('denied'));
    const wrapper = mountInbox();
    await flushPromises();
    expect(wrapper.find('[role="alert"]').text()).toBe(
      'JRC_CONTACT_CENTER.COMMON.ERROR'
    );
    expect(wrapper.find('[data-testid="loading"]').exists()).toBe(false);
    expect(wrapper.find('[data-testid="call-workspace"]').exists()).toBe(false);
  });

  it('preserves the contextual tabs and adds the eight scoped native tools after Tasks', async () => {
    const wrapper = mountInbox();
    await flushPromises();
    ['inbox-list', 'interaction-workspace', 'customer-column'].forEach(
      region => {
        expect(wrapper.find(`[data-testid="${region}"]`).exists()).toBe(true);
      }
    );
    const voiceGroup = wrapper.get('[data-channel="voice"] > button');
    await voiceGroup.trigger('click');
    expect(voiceGroup.attributes('aria-expanded')).toBe('false');
    expect(
      wrapper.get('[data-channel="voice"] > div').element.style.display
    ).toBe('none');
    await voiceGroup.trigger('click');
    expect(
      wrapper.get('[data-channel="voice"] > div').element.style.display
    ).toBe('');
    expect(wrapper.text()).toContain(call.ani);
    const tabs = wrapper
      .get('nav[aria-label="JRC_CONTACT_CENTER.INBOX_360.WORKSPACE_TABS"]')
      .findAll('button');
    expect(
      tabs.slice(0, 8).map(button => button.attributes('aria-label'))
    ).toEqual(
      [
        'CONVERSATION',
        'OVERVIEW',
        'SCRIPT',
        'CUSTOMER_DATA',
        'ORDERS',
        'CASES',
        'HISTORY',
        'TASKS',
      ].map(key => `JRC_CONTACT_CENTER.INBOX_360.${key}`)
    );
    expect(
      tabs.slice(8).map(button => button.attributes('data-conversation-tool'))
    ).toEqual([
      'conversation_actions',
      'macros',
      'conversation_info',
      'contact_attributes',
      'contact_notes',
      'shared_files',
      'previous_conversation',
      'conversation_participants',
    ]);
    tabs.slice(8).forEach(button => {
      expect(button.attributes('disabled')).toBeDefined();
    });
    await tabs[4].trigger('click');
    expect(tabs[4].attributes('aria-pressed')).toBe('true');
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER.INBOX_360.ORDERS_EMPTY'
    );
  });

  it('waits for list bootstrap before mounting a directly linked conversation', async () => {
    mocks.route.params = { accountId: '1', type: 'conversation', id: '101' };
    let resolveList;
    const dispatch = store.dispatch.bind(store);
    vi.spyOn(store, 'dispatch').mockImplementation((type, ...args) =>
      type === 'fetchAllConversations'
        ? new Promise(resolve => {
            resolveList = resolve;
          })
        : dispatch(type, ...args)
    );
    const wrapper = mountInbox();
    await flushPromises();
    expect(wrapper.find('[data-testid="conversation-panel"]').exists()).toBe(
      false
    );
    expect(store.state.filters.assigneeType).toBe('me');
    resolveList();
    await flushPromises();
    expect(wrapper.get('[data-testid="conversation-panel"]').text()).toBe('1');
  });

  it('opens a messaging conversation without dropping the authorized account or filter', async () => {
    store.state.conversationPayload = [
      { id: 101, inbox_id: 11, meta: { assignee: { id: 5 } } },
    ];
    const wrapper = mountInbox();
    await flushPromises();
    await wrapper.get('[data-testid="conversation"]').trigger('click');
    expect(mocks.router.push).toHaveBeenCalledWith({
      name: 'inbox_view_conversation',
      params: { accountId: '1', type: 'conversation', id: 101 },
      query: mocks.route.query,
    });
  });
});
