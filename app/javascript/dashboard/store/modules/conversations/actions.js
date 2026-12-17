import types from '../../mutation-types';
import ConversationApi from '../../../api/inbox/conversation';
import MessageApi from '../../../api/inbox/message';
import { MESSAGE_STATUS, MESSAGE_TYPE } from 'shared/constants/messages';
import { createPendingMessage } from 'dashboard/helper/commons';
import {
  buildConversationList,
  isOnMentionsView,
  isOnParticipatingView,
  isOnUnattendedView,
  isOnFoldersView,
} from './helpers/actionHelpers';
import messageReadActions from './actions/messageReadActions';
import messageTranslateActions from './actions/messageTranslateActions';
import * as Sentry from '@sentry/vue';
import {
  handleVoiceCallCreated,
  handleVoiceCallUpdated,
  syncConversationCallVisibility,
} from 'dashboard/helper/voice';

const activeListRequests = new WeakMap();
const activeAccessRequests = new WeakMap();
const accessKey = (state, rootGetters) =>
  `${rootGetters?.getCurrentAccountId}:${state?.accessVersion || 0}`;
const accessDenied = error => [401, 403, 404].includes(error?.response?.status);
const listFilterKey = filters =>
  JSON.stringify(
    Object.fromEntries(
      Object.entries(filters).sort(([left], [right]) =>
        left.localeCompare(right)
      )
    )
  );

export const hasMessageFailedWithExternalError = pendingMessage => {
  // This helper is used to check if the message has failed with an external error.
  // We have two cases
  // 1. Messages that fail from the UI itself (due to large attachments or a failed network):
  //    In this case, the message will have a status of failed but no external error. So we need to create that message again
  // 2. Messages sent from Chatwoot but failed to deliver to the customer for some reason (user blocking or client system down):
  //    In this case, the message will have a status of failed and an external error. So we need to retry that message
  const { content_attributes: contentAttributes, status } = pendingMessage;
  const externalError = contentAttributes?.external_error ?? '';
  return status === MESSAGE_STATUS.FAILED && externalError !== '';
};

// actions
const actions = {
  async refreshBrokerConversationAccess({ commit, state, rootGetters }, id) {
    if (state.selectedChatId !== id) return;
    const request = {};
    const access = accessKey(state, rootGetters);
    const current = () =>
      activeAccessRequests.get(state) === request &&
      accessKey(state, rootGetters) === access &&
      state.selectedChatId === id;
    activeAccessRequests.set(state, request);
    // A shared assignment event contains no per-agent write permission.
    commit(types.SET_BROKER_CONVERSATION_READ_ONLY, { id, readOnly: true });
    try {
      const { data } = await ConversationApi.show(id);
      if (
        current() &&
        data.id === id &&
        typeof data.broker_read_only === 'boolean'
      ) {
        commit(types.SET_BROKER_CONVERSATION_READ_ONLY, {
          id,
          readOnly: data.broker_read_only,
        });
      }
    } catch (error) {
      if (current() && accessDenied(error))
        commit(types.DELETE_CONVERSATION, id);
    } finally {
      if (activeAccessRequests.get(state) === request)
        activeAccessRequests.delete(state);
    }
  },

  getConversation: async ({ commit, state, rootGetters }, conversationId) => {
    const access = accessKey(state, rootGetters);
    const accountId = rootGetters.getCurrentAccountId;
    try {
      const response = await ConversationApi.show(conversationId);
      if (
        rootGetters.getCurrentAccountId !== accountId ||
        access !== accessKey(state, rootGetters)
      )
        return null;
      commit(types.UPDATE_CONVERSATION, response.data);
      commit(`contacts/${types.SET_CONTACT_ITEM}`, response.data.meta.sender);
      return response.data;
    } catch (error) {
      if (accessDenied(error))
        commit(types.DELETE_CONVERSATION, conversationId);
    }
    return null;
  },

  fetchAllConversations: async ({ commit, state, dispatch, rootGetters }) => {
    const access = accessKey(state, rootGetters);
    const accountId = rootGetters.getCurrentAccountId;
    const request = {};
    activeListRequests.set(state, request);
    const ownsRequest = () =>
      rootGetters.getCurrentAccountId === accountId &&
      access === accessKey(state, rootGetters) &&
      activeListRequests.get(state) === request;
    const params = { ...state.conversationFilters };
    const filterKey = listFilterKey(params);
    commit(types.SET_LIST_LOADING_STATUS);
    try {
      const {
        data: { data },
      } = await ConversationApi.get(params);
      if (
        !ownsRequest() ||
        listFilterKey(state.conversationFilters) !== filterKey
      )
        return null;
      buildConversationList(
        { commit, dispatch },
        params,
        data,
        params.assigneeType
      );
      return data;
    } catch {
      if (ownsRequest()) commit(types.SET_LIST_ERROR_STATUS);
    } finally {
      if (ownsRequest()) {
        commit(types.CLEAR_LIST_LOADING_STATUS);
        activeListRequests.delete(state);
      }
    }
    return null;
  },

  fetchFilteredConversations: async (
    { commit, dispatch, state, rootGetters },
    params
  ) => {
    const access = accessKey(state, rootGetters);
    const accountId = rootGetters.getCurrentAccountId;
    const request = {};
    activeListRequests.set(state, request);
    const ownsRequest = () =>
      rootGetters.getCurrentAccountId === accountId &&
      access === accessKey(state, rootGetters) &&
      activeListRequests.get(state) === request;
    commit(types.SET_LIST_LOADING_STATUS);
    try {
      const { data } = await ConversationApi.filter(params);
      if (!ownsRequest()) return;
      buildConversationList(
        { commit, dispatch },
        params,
        data,
        'appliedFilters'
      );
    } catch {
      if (ownsRequest()) commit(types.SET_LIST_ERROR_STATUS);
    } finally {
      if (ownsRequest()) {
        commit(types.CLEAR_LIST_LOADING_STATUS);
        activeListRequests.delete(state);
      }
    }
  },

  emptyAllConversations({ commit }) {
    commit(types.EMPTY_ALL_CONVERSATION);
  },

  clearSelectedState({ commit }) {
    commit(types.CLEAR_CURRENT_CHAT_WINDOW);
  },

  fetchPreviousMessages: async ({ commit, state, rootGetters }, data) => {
    const access = accessKey(state, rootGetters);
    try {
      const {
        data: { meta, payload },
      } = await MessageApi.getPreviousMessages(data);
      if (access !== accessKey(state, rootGetters)) return;
      commit(`conversationMetadata/${types.SET_CONVERSATION_METADATA}`, {
        id: data.conversationId,
        data: meta,
      });
      commit(types.SET_PREVIOUS_CONVERSATIONS, {
        id: data.conversationId,
        data: payload,
      });
      if (!payload.length) {
        commit(types.SET_ALL_MESSAGES_LOADED, data.conversationId);
      }
    } catch (error) {
      if (accessDenied(error))
        commit(types.DELETE_CONVERSATION, data.conversationId);
    }
  },

  fetchAllAttachments: async (
    { commit, dispatch, state, rootGetters },
    conversationId
  ) => {
    const access = accessKey(state, rootGetters);
    try {
      const { data } = await ConversationApi.getAllAttachments(conversationId);
      if (access !== accessKey(state, rootGetters)) return false;
      commit(types.SET_ALL_ATTACHMENTS, {
        id: conversationId,
        data: data.payload,
      });
      return true;
    } catch (error) {
      if (access !== accessKey(state, rootGetters)) return false;
      if (accessDenied(error)) {
        dispatch('revokeConversationAccess', conversationId);
        return false;
      }
      Sentry.setContext('Conversation', {
        id: conversationId,
      });
      Sentry.captureException(error);
      return false;
    }
  },

  syncActiveConversationMessages: async (
    { commit, state, dispatch, rootGetters },
    { conversationId }
  ) => {
    const access = accessKey(state, rootGetters);
    const { allConversations, syncConversationsMessages } = state;
    const lastMessageId = syncConversationsMessages[conversationId];
    const selectedChat = allConversations.find(
      conversation => conversation.id === conversationId
    );
    if (!selectedChat) return;
    try {
      const { messages } = selectedChat;
      // Fetch all the messages after the last message id
      const {
        data: { meta, payload },
      } = await MessageApi.getPreviousMessages({
        conversationId,
        after: lastMessageId,
      });
      if (access !== accessKey(state, rootGetters)) return;
      commit(`conversationMetadata/${types.SET_CONVERSATION_METADATA}`, {
        id: conversationId,
        data: meta,
      });
      // Find the messages that are not already present in the store
      const missingMessages = payload.filter(
        message => !messages.find(item => item.id === message.id)
      );
      selectedChat.messages.push(...missingMessages);
      // Sort the messages by created_at
      const sortedMessages = selectedChat.messages.sort((a, b) => {
        return new Date(a.created_at) - new Date(b.created_at);
      });
      commit(types.SET_MISSING_MESSAGES, {
        id: conversationId,
        data: sortedMessages,
      });
      commit(types.SET_LAST_MESSAGE_ID_IN_SYNC_CONVERSATION, {
        conversationId,
        messageId: null,
      });
      dispatch('markMessagesRead', { id: conversationId }, { root: true });
    } catch (error) {
      if (accessDenied(error))
        commit(types.DELETE_CONVERSATION, conversationId);
    }
  },

  setConversationLastMessageId: async (
    { commit, state },
    { conversationId }
  ) => {
    const { allConversations } = state;
    const selectedChat = allConversations.find(
      conversation => conversation.id === conversationId
    );
    if (!selectedChat) return;
    const { messages } = selectedChat;
    const lastMessage = messages.last();
    if (!lastMessage) return;
    commit(types.SET_LAST_MESSAGE_ID_IN_SYNC_CONVERSATION, {
      conversationId,
      messageId: lastMessage.id,
    });
  },

  async setActiveChat({ commit, dispatch }, { data, after }) {
    commit(types.SET_CURRENT_CHAT_WINDOW, data);
    commit(types.CLEAR_ALL_MESSAGES_LOADED, data.id);
    if (data.dataFetched === undefined) {
      try {
        await dispatch('fetchPreviousMessages', {
          after,
          before: data.messages[0].id,
          conversationId: data.id,
        });
        commit(types.SET_CHAT_DATA_FETCHED, data.id);
      } catch (error) {
        // Ignore error
      }
    }
  },

  assignAgent: async (
    { dispatch, rootGetters },
    { conversationId, agentId, assigneeType }
  ) => {
    const accountId = rootGetters.getCurrentAccountId;
    const userId = rootGetters.getCurrentUserID;
    try {
      const response = await ConversationApi.assignAgent({
        conversationId,
        agentId,
        assigneeType,
      });
      if (
        rootGetters.getCurrentAccountId !== accountId ||
        rootGetters.getCurrentUserID !== userId
      )
        return false;
      await dispatch('setCurrentChatAssignee', {
        conversationId,
        assignee: response.data,
        assigneeType,
      });
      return true;
    } catch (error) {
      return false;
    }
  },

  setCurrentChatAssignee(
    { commit },
    { conversationId, assignee, assigneeType }
  ) {
    commit(types.ASSIGN_AGENT, { conversationId, assignee, assigneeType });
  },

  assignTeam: async ({ dispatch, rootGetters }, { conversationId, teamId }) => {
    const accountId = rootGetters.getCurrentAccountId;
    const userId = rootGetters.getCurrentUserID;
    try {
      const response = await ConversationApi.assignTeam({
        conversationId,
        teamId,
      });
      if (
        rootGetters.getCurrentAccountId !== accountId ||
        rootGetters.getCurrentUserID !== userId
      )
        return false;
      await dispatch('setCurrentChatTeam', {
        team: response.data,
        conversationId,
      });
      return true;
    } catch (error) {
      return false;
    }
  },

  setCurrentChatTeam({ commit }, { team, conversationId }) {
    commit(types.ASSIGN_TEAM, { team, conversationId });
  },

  toggleStatus: async (
    { commit },
    { conversationId, status, snoozedUntil = null, customAttributes = null }
  ) => {
    try {
      // Update custom attributes first if provided
      if (customAttributes) {
        await ConversationApi.updateCustomAttributes({
          conversationId,
          customAttributes,
        });
        commit(types.UPDATE_CONVERSATION_CUSTOM_ATTRIBUTES, {
          conversationId,
          customAttributes,
        });
      }

      const {
        data: {
          payload: {
            current_status: updatedStatus,
            snoozed_until: updatedSnoozedUntil,
          } = {},
        } = {},
      } = await ConversationApi.toggleStatus({
        conversationId,
        status,
        snoozedUntil,
      });
      commit(types.CHANGE_CONVERSATION_STATUS, {
        conversationId,
        status: updatedStatus,
        snoozedUntil: updatedSnoozedUntil,
      });
    } catch (error) {
      // Handle error
    }
  },

  createPendingMessageAndSend: async ({ dispatch }, data) => {
    const pendingMessage = createPendingMessage(data);
    dispatch('sendMessageWithData', pendingMessage);
  },

  sendMessageWithData: async ({ commit }, pendingMessage) => {
    const { conversation_id: conversationId, id } = pendingMessage;
    const isRetry = hasMessageFailedWithExternalError(pendingMessage);
    try {
      commit(types.ADD_MESSAGE, {
        ...pendingMessage,
        status: isRetry ? pendingMessage.status : MESSAGE_STATUS.PROGRESS,
      });
      const response = isRetry
        ? await MessageApi.retry(conversationId, id)
        : await MessageApi.create(pendingMessage);
      const { new_message: newMessage, ...originalMessage } = response.data;
      commit(types.ADD_MESSAGE, {
        ...originalMessage,
        status: isRetry ? response.data.status : MESSAGE_STATUS.SENT,
      });
      commit(types.ADD_CONVERSATION_ATTACHMENTS, {
        ...originalMessage,
        status: isRetry ? response.data.status : MESSAGE_STATUS.SENT,
      });
      if (newMessage) {
        commit(types.ADD_MESSAGE, newMessage);
        commit(types.ADD_CONVERSATION_ATTACHMENTS, newMessage);
      }
    } catch (error) {
      const errorMessage = error.response
        ? error.response.data.error
        : undefined;
      commit(types.ADD_MESSAGE, {
        ...pendingMessage,
        meta: {
          error: errorMessage,
        },
        status: MESSAGE_STATUS.FAILED,
      });
      throw error;
    }
  },

  addMessage({ commit, rootGetters }, message) {
    commit(types.ADD_MESSAGE, message);
    if (message.message_type === MESSAGE_TYPE.INCOMING) {
      commit(types.SET_CONVERSATION_CAN_REPLY, {
        conversationId: message.conversation_id,
        canReply: true,
      });
      commit(types.ADD_CONVERSATION_ATTACHMENTS, message);
    }
    handleVoiceCallCreated(
      message,
      rootGetters?.getCurrentUserID,
      rootGetters?.getCurrentUserAvailability
    );
  },

  updateMessage({ commit, rootGetters }, message) {
    commit(types.ADD_MESSAGE, message);
    handleVoiceCallUpdated(
      commit,
      message,
      rootGetters?.getCurrentUserID,
      rootGetters?.getCurrentUserAvailability
    );
  },

  deleteMessage: async function deleteLabels(
    { commit },
    { conversationId, messageId }
  ) {
    try {
      const { data } = await MessageApi.delete(conversationId, messageId);
      commit(types.ADD_MESSAGE, data);
      commit(types.DELETE_CONVERSATION_ATTACHMENTS, data);
    } catch (error) {
      throw new Error(error);
    }
  },

  deleteConversation: async ({ commit, dispatch }, conversationId) => {
    try {
      await ConversationApi.delete(conversationId);
      commit(types.DELETE_CONVERSATION, conversationId);
      dispatch('conversationStats/get', {}, { root: true });
    } catch (error) {
      throw new Error(error);
    }
  },

  revokeConversationAccess({ commit, state, dispatch }, conversationId) {
    activeListRequests.delete(state);
    commit(types.INVALIDATE_CONVERSATION_ACCESS);
    if (conversationId) commit(types.DELETE_CONVERSATION, conversationId);
    else commit(types.EMPTY_ALL_CONVERSATION);
    dispatch('notifications/clear', null, { root: true });
    dispatch('contactConversations/clear', null, { root: true });
    dispatch('conversationMetadata/clear', null, { root: true });
    dispatch('conversationSearch/clearSearchResults', null, { root: true });
  },

  addConversation({ commit, state, dispatch, rootState }, conversation) {
    const { currentInbox, appliedFilters } = state;
    const {
      inbox_id: inboxId,
      meta: { sender },
    } = conversation;
    const hasAppliedFilters = !!appliedFilters.length;
    const isMatchingInboxFilter =
      !currentInbox || Number(currentInbox) === inboxId;
    if (
      !hasAppliedFilters &&
      !isOnFoldersView(rootState) &&
      !isOnMentionsView(rootState) &&
      !isOnParticipatingView(rootState) &&
      !isOnUnattendedView(rootState) &&
      isMatchingInboxFilter
    ) {
      commit(types.ADD_CONVERSATION, conversation);
      dispatch('contacts/setContact', sender);
    }
  },

  addMentions({ dispatch, rootState }, conversation) {
    if (isOnMentionsView(rootState)) {
      dispatch('updateConversation', conversation);
    }
  },

  addUnattended({ dispatch, rootState }, conversation) {
    if (isOnUnattendedView(rootState)) {
      dispatch('updateConversation', conversation);
    }
  },

  updateConversation({ commit, dispatch, rootGetters }, conversation) {
    const sender = conversation.meta?.sender;

    commit(types.UPDATE_CONVERSATION, conversation);
    syncConversationCallVisibility(conversation, rootGetters?.getCurrentUserID);

    dispatch('conversationLabels/setConversationLabel', {
      id: conversation.id,
      data: conversation.labels,
    });

    if (sender) dispatch('contacts/setContact', sender);
  },

  updateConversationLastActivity(
    { commit },
    { conversationId, lastActivityAt }
  ) {
    commit(types.UPDATE_CONVERSATION_LAST_ACTIVITY, {
      lastActivityAt,
      conversationId,
    });
  },

  setChatStatusFilter({ commit }, data) {
    commit(types.CHANGE_CHAT_STATUS_FILTER, data);
  },

  setChatSortFilter({ commit }, data) {
    commit(types.CHANGE_CHAT_SORT_FILTER, data);
  },

  updateAssignee({ commit }, data) {
    commit(types.UPDATE_ASSIGNEE, data);
  },

  updateConversationContact({ commit }, data) {
    if (data.id) {
      commit(`contacts/${types.SET_CONTACT_ITEM}`, data);
    }
    commit(types.UPDATE_CONVERSATION_CONTACT, data);
  },

  setActiveInbox({ commit }, inboxId) {
    commit(types.SET_ACTIVE_INBOX, inboxId);
  },

  muteConversation: async ({ commit, rootGetters }, conversationId) => {
    const accountId = rootGetters.getCurrentAccountId;
    const userId = rootGetters.getCurrentUserID;
    try {
      await ConversationApi.mute(conversationId);
      if (
        rootGetters.getCurrentAccountId !== accountId ||
        rootGetters.getCurrentUserID !== userId
      )
        return false;
      commit(types.MUTE_CONVERSATION, conversationId);
      return true;
    } catch (error) {
      return false;
    }
  },

  unmuteConversation: async ({ commit, rootGetters }, conversationId) => {
    const accountId = rootGetters.getCurrentAccountId;
    const userId = rootGetters.getCurrentUserID;
    try {
      await ConversationApi.unmute(conversationId);
      if (
        rootGetters.getCurrentAccountId !== accountId ||
        rootGetters.getCurrentUserID !== userId
      )
        return false;
      commit(types.UNMUTE_CONVERSATION, conversationId);
      return true;
    } catch (error) {
      return false;
    }
  },

  sendEmailTranscript: async (_, { conversationId, email }) => {
    await ConversationApi.sendEmailTranscript({ conversationId, email });
  },

  updateCustomAttributes: async (
    { commit },
    { conversationId, customAttributes }
  ) => {
    try {
      const response = await ConversationApi.updateCustomAttributes({
        conversationId,
        customAttributes,
      });
      const { custom_attributes } = response.data;
      commit(types.UPDATE_CONVERSATION_CUSTOM_ATTRIBUTES, {
        conversationId,
        customAttributes: custom_attributes,
      });
    } catch (error) {
      // Handle error
    }
  },

  setConversationFilters({ commit }, data) {
    commit(types.SET_CONVERSATION_FILTERS, data);
  },

  clearConversationFilters({ commit }) {
    commit(types.CLEAR_CONVERSATION_FILTERS);
  },

  setChatListFilters({ commit }, data) {
    commit(types.SET_CHAT_LIST_FILTERS, data);
  },

  updateChatListFilters({ commit }, data) {
    commit(types.UPDATE_CHAT_LIST_FILTERS, data);
  },

  assignPriority: async ({ dispatch }, { conversationId, priority }) => {
    try {
      await ConversationApi.togglePriority({
        conversationId,
        priority,
      });

      dispatch('setCurrentChatPriority', {
        priority,
        conversationId,
      });
    } catch (error) {
      // Handle error
    }
  },

  setCurrentChatPriority({ commit }, { priority, conversationId }) {
    commit(types.ASSIGN_PRIORITY, { priority, conversationId });
  },

  setContextMenuChatId({ commit }, chatId) {
    commit(types.SET_CONTEXT_MENU_CHAT_ID, chatId);
  },

  getInboxCaptainAssistantById: async ({ commit }, conversationId) => {
    try {
      const response = await ConversationApi.getInboxAssistant(conversationId);
      commit(types.SET_INBOX_CAPTAIN_ASSISTANT, response.data);
    } catch (error) {
      // Handle error
    }
  },

  ...messageReadActions,
  ...messageTranslateActions,
};

export default actions;
