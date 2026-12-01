import { shallowMount } from '@vue/test-utils';
import { createStore } from 'vuex';
import Message from '../Message.vue';
import LegacyHistoryBubble from '../bubbles/LegacyHistory.vue';
import MessageError from '../MessageError.vue';
import ContextMenu from 'dashboard/modules/conversations/components/MessageContextMenu.vue';

vi.mock('vue-router', () => ({
  useRoute: () => ({ query: { messageId: '5' } }),
}));

describe('A legacy timeline message', () => {
  it.each([false, true])('sets interactions for legacyHistory=%s', legacy => {
    const wrapper = shallowMount(Message, {
      props: {
        id: 5,
        inboxId: 8,
        conversationId: 3,
        currentUserId: 2,
        status: 'failed',
        messageType: 1,
        createdAt: 1700000000,
        content: 'Original form text',
        contentType: 'form',
        contentAttributes: { externalError: 'Expired request' },
        legacyHistory: legacy,
        legacyInboxName: 'Previous inbox',
        inboxSupportsReplyTo: { outgoing: true },
      },
      global: {
        plugins: [
          createStore({
            modules: {
              inboxes: {
                namespaced: true,
                getters: { getInbox: () => () => ({}) },
              },
            },
          }),
        ],
      },
    });

    expect(wrapper.findComponent(LegacyHistoryBubble).exists()).toBe(legacy);
    expect(wrapper.findComponent(ContextMenu).exists()).toBe(!legacy);
    expect(wrapper.findComponent(MessageError).exists()).toBe(!legacy);
    expect(wrapper.attributes('id')).toBe(legacy ? undefined : 'message5');
    wrapper.unmount();
  });
});
