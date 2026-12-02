<script>
import { mapGetters } from 'vuex';
import { useAlert, useTrack } from 'dashboard/composables';
import TableFooter from 'dashboard/components/widgets/TableFooter.vue';

import NotificationTable from './NotificationTable.vue';
import { approvalNotificationRoute } from '../approvalNotificationRoute';
import { endingNotificationRoute } from '../endingNotificationRoute';

import { ACCOUNT_EVENTS } from '../../../../helper/AnalyticsHelper/events';
export default {
  components: {
    NotificationTable,
    TableFooter,
  },
  computed: {
    ...mapGetters({
      accountId: 'getCurrentAccountId',
      currentUserId: 'getCurrentUserID',
      meta: 'notifications/getMeta',
      records: 'notifications/getNotifications',
      uiFlags: 'notifications/getUIFlags',
    }),
  },
  mounted() {
    this.$store.dispatch('notifications/get', { page: 1 });
  },
  methods: {
    onPageChange(page) {
      window.history.pushState({}, null, `${this.$route.path}?page=${page}`);
      this.$store.dispatch('notifications/get', { page });
    },
    async openEndingNotification(notification) {
      const accountId = this.accountId;
      const userId = this.currentUserId;
      const target = endingNotificationRoute(notification, accountId);
      if (!target) return;
      try {
        const read = await this.$store.dispatch('notifications/read', {
          id: notification.id,
          primaryActorId: notification.primary_actor_id,
          primaryActorType: notification.primary_actor_type,
          unreadCount: this.meta.unreadCount,
          requireSuccess: true,
        });
        if (read !== true) return;
        if (
          String(this.accountId) === String(accountId) &&
          String(this.currentUserId) === String(userId)
        )
          this.$router.push(target);
      } catch {
        if (
          String(this.accountId) === String(accountId) &&
          String(this.currentUserId) === String(userId)
        )
          useAlert(
            this.$t(
              'JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.NOTIFICATION_OPEN_FAILED'
            )
          );
      }
    },
    openConversation(notification) {
      if (notification.notification_type === 'contact_center_ending_action') {
        this.openEndingNotification(notification);
        return;
      }
      if (notification.notification_type === 'approval_event') {
        const target = approvalNotificationRoute(notification, this.accountId);
        if (!target) return;
        this.$store.dispatch('notifications/read', {
          id: notification.id,
          primaryActorId: notification.primary_actor_id,
          primaryActorType: notification.primary_actor_type,
          unreadCount: this.meta.unreadCount,
        });
        this.$router.push(target);
        return;
      }
      if (notification.notification_type === 'service_desk_clock') {
        this.$store.dispatch('notifications/read', {
          id: notification.id,
          primaryActorId: notification.primary_actor_id,
          primaryActorType: notification.primary_actor_type,
          unreadCount: this.meta.unreadCount,
        });
        this.$router.push(
          `/app/accounts/${this.accountId}/service-desk/tickets/${notification.primary_actor_id}`
        );
        return;
      }
      if (notification.notification_type === 'relationship_action') {
        if (
          String(notification.account_id) !== String(this.accountId) ||
          notification.primary_actor_type !== 'JrcRelationship::Action' ||
          !notification.primary_actor
        )
          return;
        this.$store.dispatch('notifications/read', {
          id: notification.id,
          primaryActorId: notification.primary_actor_id,
          primaryActorType: notification.primary_actor_type,
          unreadCount: this.meta.unreadCount,
        });
        this.$router.push({
          name: 'jrc_relationship_actions',
          params: { accountId: this.accountId },
          query: {
            assignment_id: notification.primary_actor.assignment_id,
            action_id: notification.primary_actor_id,
          },
        });
        return;
      }
      const {
        primary_actor_id: primaryActorId,
        primary_actor_type: primaryActorType,
        primary_actor: { id: conversationId },
        notification_type: notificationType,
      } = notification;

      useTrack(ACCOUNT_EVENTS.OPEN_CONVERSATION_VIA_NOTIFICATION, {
        notificationType,
      });
      this.$store.dispatch('notifications/read', {
        id: notification.id,
        primaryActorId,
        primaryActorType,
        unreadCount: this.meta.unreadCount,
      });

      this.$router.push(
        `/app/accounts/${this.accountId}/conversations/${conversationId}`
      );
    },
    onMarkAllDoneClick() {
      useTrack(ACCOUNT_EVENTS.MARK_AS_READ_NOTIFICATIONS);
      this.$store.dispatch('notifications/readAll');
    },
  },
};
</script>

<template>
  <div class="h-full overflow-y-auto">
    <div class="flex flex-col h-full">
      <NotificationTable
        :notifications="records"
        :is-loading="uiFlags.isFetching"
        :is-updating="uiFlags.isUpdating"
        :on-click-notification="openConversation"
        :on-mark-all-done-click="onMarkAllDoneClick"
      />
      <TableFooter
        class="border-t border-n-weak"
        :current-page="Number(meta.currentPage)"
        :total-count="meta.count"
        :page-size="15"
        @page-change="onPageChange"
      />
    </div>
  </div>
</template>
