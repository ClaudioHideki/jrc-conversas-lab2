import {
  ROLES,
  CONVERSATION_PERMISSIONS,
} from 'dashboard/constants/permissions';
import { getUserPermissions } from 'dashboard/helper/permissionsHelper';
import wootConstants from 'dashboard/constants/globals';
import ConversationAPI from 'dashboard/api/conversations';
import {
  ASSIGNEE_FILTERS,
  matchesAssigneeFilter,
} from 'dashboard/routes/dashboard/inbox/omnichannelFilters';

class AudioNotificationStore {
  constructor(store) {
    this.store = store;
  }

  isMessageFromMyInbox = async (message, userId) => {
    const accountId = this.store.getters.getCurrentAccountId;
    if (!message.inbox_id || Number(message.account_id) !== Number(accountId)) {
      return false;
    }

    if (
      this.memberInboxRequest?.accountId !== accountId ||
      Date.now() >= this.memberInboxRequest.expiresAt
    ) {
      this.memberInboxRequest = {
        accountId,
        expiresAt: Date.now() + 15000,
        response: ConversationAPI.sharedContext(accountId, 'member').catch(
          () => null
        ),
      };
    }

    const request = this.memberInboxRequest;
    const response = await request.response;
    const scope = response?.data?.meta?.shared_scope;
    const inboxId = Number(message.inbox_id);
    if (
      this.memberInboxRequest !== request ||
      this.store.getters.getCurrentAccountId !== accountId ||
      !scope?.member_inbox_ids?.includes(inboxId)
    )
      return false;

    const cached = this.store.getters.getConversationById(
      message.conversation_id
    );
    const assigneeId = message.conversation?.assignee_id;
    const meta = {
      ...cached?.meta,
      assignee: assigneeId ? { id: assigneeId } : null,
    };
    return matchesAssigneeFilter(
      { inbox_id: inboxId, meta },
      ASSIGNEE_FILTERS.ME,
      userId,
      scope.inbox_ids || [],
      true,
      scope.broker_member_inbox_ids || []
    );
  };

  hasUnreadConversation = () => {
    const mineConversation = this.store.getters.getMineChats({
      assigneeType: 'me',
      status: 'open',
    });

    return mineConversation.some(conv => conv.unread_count > 0);
  };

  isMessageFromPendingConversation = (message = {}) => {
    const { conversation_id: conversationId } = message || {};
    if (!conversationId) return false;

    const activeConversation =
      this.store.getters.getConversationById(conversationId);
    return activeConversation?.status === wootConstants.STATUS_TYPE.PENDING;
  };

  isMessageFromCurrentConversation = message => {
    return this.store.getters.getSelectedChat?.id === message.conversation_id;
  };

  hasConversationPermission = user => {
    const currentAccountId = this.store.getters.getCurrentAccountId;
    // Get the user permissions for the current account
    const userPermissions = getUserPermissions(user, currentAccountId);
    // Check if the user has the required permissions
    const hasRequiredPermission = [...ROLES, ...CONVERSATION_PERMISSIONS].some(
      permission => userPermissions.includes(permission)
    );
    return hasRequiredPermission;
  };
}

export default AudioNotificationStore;
