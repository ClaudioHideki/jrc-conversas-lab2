import { flushPromises, shallowMount } from '@vue/test-utils';
import { nextTick, reactive } from 'vue';
import ConversationApi from 'dashboard/api/inbox/conversation';
import MessagesView from '../MessagesView.vue';

describe('MessagesView publication clock', () => {
  it.each([false, true])(
    'preserves message order and respects broker_read_only=%s',
    async readOnly => {
      const messages = [
        { id: 1, message_type: 0, created_at: 100, broker_published_at: 300 },
        { id: 2, message_type: 0, created_at: 200 },
      ];
      const wrapper = shallowMount(
        {
          ...MessagesView,
          setup: () => ({}),
          created: [],
          mounted: [],
          unmounted: [],
          computed: {
            ...MessagesView.computed,
            currentChat: () => ({
              id: 1,
              agent_last_seen_at: 250,
              messages,
              can_reply: true,
              broker_read_only: readOnly,
            }),
            currentUserId: () => 1,
            currentAccountId: () => 1,
            conversationMetadata: () => () => ({}),
            isAnEmailChannel: () => false,
            inboxSupportsReplyTo: () => ({ incoming: false, outgoing: false }),
            getMessages: () => messages,
            shouldShowSpinner: () => false,
            shouldShowLabelSuggestions: () => false,
            replyWindowBannerMessage: () => '',
            hasDuplicateInstagramInbox: () => false,
            inbox: () => ({}),
            typingUsersList: () => [],
          },
        },
        { global: { mocks: { $store: { getters: {}, dispatch: vi.fn() } } } }
      );
      expect(wrapper.vm.readMessages.map(message => message.id)).toEqual([2]);
      expect(wrapper.vm.unReadMessages.map(message => message.id)).toEqual([1]);
      expect(
        wrapper.findComponent({ name: 'MessageList' }).props('firstUnreadId')
      ).toBe(1);
      expect(wrapper.vm.getMessages).toEqual(messages);
      expect(
        wrapper.findComponent({ name: 'ResizableEditorWrapper' }).exists()
      ).toBe(!readOnly);
      const dispatch = wrapper.vm.$store.dispatch;
      dispatch.mockClear();
      wrapper.vm.makeMessagesRead();
      await wrapper.vm.handleMessageRetry({ id: 2 });
      expect(dispatch.mock.calls.map(([action]) => action)).toEqual(
        readOnly ? [] : ['markMessagesRead', 'sendMessageWithData']
      );
      wrapper.unmount();
    }
  );
});

describe('MessagesView legacy inbox history', () => {
  const mountTimeline = () => {
    const chat = reactive({
      id: 17,
      inbox_id: 10,
      agent_last_seen_at: 0,
      dataFetched: true,
      can_reply: true,
      messages: [
        { id: 50, inbox_id: 10, message_type: 0, created_at: 1767225600 },
      ],
    });
    const page = reactive({ allMessagesLoaded: true, configured: true });
    const wrapper = shallowMount(
      {
        ...MessagesView,
        setup: () => ({}),
        created: [],
        mounted: [],
        unmounted: [],
        computed: {
          ...MessagesView.computed,
          currentChat: () => chat,
          currentUserId: () => 1,
          currentAccountId: () => 2,
          conversationMetadata: () => () => ({
            legacy_history_configured: page.configured,
          }),
          listLoadingStatus: () => page.allMessagesLoaded,
          isAnEmailChannel: () => false,
          inboxSupportsReplyTo: () => ({ incoming: true, outgoing: true }),
          getMessages: () => chat.messages,
          shouldShowLabelSuggestions: () => false,
          hasDuplicateInstagramInbox: () => false,
          inbox: () => ({}),
          typingUsersList: () => [],
        },
      },
      {
        global: {
          mocks: {
            $store: { getters: {}, dispatch: vi.fn() },
            $t: key => key,
          },
          stubs: {
            transition: false,
            MessageList: {
              name: 'MessageList',
              props: ['messages'],
              template: '<ul><slot name="beforeAll" /></ul>',
            },
          },
        },
      }
    );
    wrapper.vm.isLoadingPrevious = false;
    wrapper.vm.conversationPanel = wrapper.element.querySelector(
      '.conversation-panel'
    );
    return { chat, page, wrapper };
  };

  const historyMessage = (id, fields = {}) => ({
    id,
    inbox_id: 4,
    conversation_id: 3,
    message_type: 0,
    created_at: 1767225600,
    legacy_created_at: '2026-01-01T00:00:00.010000Z',
    legacy_history: true,
    legacy_inbox_name: 'Previous WhatsApp',
    ...fields,
  });

  const historyPage = (payload, nextCursor = null) => ({
    data: { payload, meta: { next_cursor: nextCursor } },
  });

  const loadHistory = async wrapper => {
    await wrapper
      .get('[data-testid="timeline-older-messages-load"]')
      .trigger('click');
    await flushPromises();
  };

  const timelineItems = wrapper =>
    wrapper.findComponent({ name: 'MessageList' }).props('messages');

  it('uses its own cursor and de-duplicates only proved copies and repeated origins', async () => {
    const { chat, page, wrapper } = mountTimeline();
    const request = vi.spyOn(ConversationApi, 'getLegacyHistory');
    const sameText = { content: 'Repeated text' };
    const newerLegacy = historyMessage(12, {
      ...sameText,
      legacy_created_at: '2026-01-01T00:00:00.018000Z',
      legacy_duplicate_message_ids: [49],
    });
    const olderLegacy = historyMessage(13, sameText);
    chat.messages.unshift({ ...chat.messages[0], id: 49, ...sameText });
    request
      .mockResolvedValueOnce(historyPage([newerLegacy], 'past:page'))
      .mockResolvedValueOnce(historyPage([newerLegacy, olderLegacy]));

    page.configured = false;
    await nextTick();
    expect(
      wrapper.find('[data-testid="timeline-older-messages-load"]').exists()
    ).toBe(false);
    page.configured = true;
    page.allMessagesLoaded = false;
    await nextTick();
    await loadHistory(wrapper);
    expect(wrapper.vm.$store.dispatch).toHaveBeenCalledWith(
      'fetchPreviousMessages',
      { conversationId: 17, before: 49 }
    );
    expect(request).not.toHaveBeenCalled();
    page.allMessagesLoaded = true;
    await nextTick();
    await loadHistory(wrapper);
    await loadHistory(wrapper);

    expect(request.mock.calls).toEqual([
      [{ accountId: 2, conversationId: 17, before: null }],
      [{ accountId: 2, conversationId: 17, before: 'past:page' }],
    ]);
    expect(timelineItems(wrapper).map(message => message.id)).toEqual([
      50, 13, 12,
    ]);
    expect(chat.messages.map(message => message.id)).toEqual([49, 50]);
    expect(wrapper.vm.unReadMessages.map(message => message.id)).toEqual([50]);
    request.mockRestore();
    wrapper.unmount();
  });

  it('keeps the active timeline after a transient error and retries the same cursor', async () => {
    const { wrapper } = mountTimeline();
    const request = vi
      .spyOn(ConversationApi, 'getLegacyHistory')
      .mockResolvedValueOnce(historyPage([historyMessage(12)], 'same-page'))
      .mockRejectedValueOnce(new Error('timeout'))
      .mockResolvedValueOnce(historyPage([historyMessage(13)]));

    await loadHistory(wrapper);
    await loadHistory(wrapper);
    expect(wrapper.find('[role="alert"]').exists()).toBe(true);
    expect(timelineItems(wrapper).map(message => message.id)).toEqual([50, 12]);
    await loadHistory(wrapper);

    expect(request.mock.calls.map(([query]) => query.before)).toEqual([
      null,
      'same-page',
      'same-page',
    ]);
    expect(wrapper.find('[role="alert"]').exists()).toBe(false);
    request.mockRestore();
    wrapper.unmount();
  });

  it('discards a late page after navigating away and back', async () => {
    const { chat, wrapper } = mountTimeline();
    let resolve;
    const request = vi.spyOn(ConversationApi, 'getLegacyHistory');
    request.mockReturnValueOnce(
      new Promise(done => {
        resolve = done;
      })
    );

    await loadHistory(wrapper);
    chat.id = 18;
    await nextTick();
    chat.id = 17;
    await nextTick();
    resolve(historyPage([historyMessage(12)]));
    await flushPromises();

    expect(timelineItems(wrapper).map(message => message.id)).toEqual([50]);
    request.mockRestore();
    wrapper.unmount();
  });

  it('removes historical content when a later page denies origin access', async () => {
    const { wrapper } = mountTimeline();
    const request = vi
      .spyOn(ConversationApi, 'getLegacyHistory')
      .mockResolvedValueOnce(historyPage([historyMessage(12)], 'revoked'))
      .mockRejectedValueOnce({ response: { status: 403 } });

    await loadHistory(wrapper);
    expect(timelineItems(wrapper).map(message => message.id)).toEqual([50, 12]);
    await loadHistory(wrapper);

    expect(timelineItems(wrapper).map(message => message.id)).toEqual([50]);
    expect(
      wrapper.find('[data-testid="timeline-older-messages-load"]').exists()
    ).toBe(false);
    request.mockRestore();
    wrapper.unmount();
  });
});
