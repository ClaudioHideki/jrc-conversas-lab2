<script setup>
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import Panel from './ServiceDeskPanel.vue';
import TicketSummary from './TicketSummary.vue';
import TicketTimeline from './TicketTimeline.vue';

defineProps({
  ticket: { type: Object, required: true },
  activeTab: { type: String, required: true },
  fileRevision: { type: Number, default: 0 },
});
defineEmits(['edit', 'assign', 'tab']);
const { t } = useI18n();
</script>

<template>
  <aside
    class="grid min-w-0 content-start gap-4 xl:border-s xl:border-n-weak xl:ps-4"
    data-testid="ticket-information"
  >
    <Panel
      :title="t('JRC_SERVICE_DESK.DETAIL_REVIEW.information')"
      flat
    >
      <template #actions>
        <div class="flex flex-wrap justify-end gap-2">
          <Button
            v-if="ticket.permissions.update"
            size="xs"
            color="slate"
            variant="ghost"
            icon="i-lucide-pencil"
            :label="t('JRC_SERVICE_DESK.COMMON.edit')"
            @click="$emit('edit')"
          />
          <Button
            v-if="!ticket.assignee && ticket.permissions.assign"
            size="xs"
            variant="outline"
            icon="i-lucide-user-round-plus"
            :label="t('JRC_SERVICE_DESK.DETAIL_REVIEW.assign')"
            @click="$emit('assign')"
          />
        </div>
      </template>
      <TicketSummary
        :ticket="ticket"
        compact
        separate-requester
      />
    </Panel>
    <Panel
      :title="t('JRC_SERVICE_DESK.REDESIGN_DETAIL.customer')"
      flat
    >
      <div class="grid gap-2 break-words text-sm">
        <p class="flex gap-2">
          <span
            class="i-lucide-user mt-0.5 size-4 shrink-0 text-n-slate-11"
            aria-hidden="true"
          />
          {{ ticket.requester?.name || t('JRC_SERVICE_DESK.COMMON.no_value') }}
        </p>
        <p v-if="ticket.company?.name">{{ ticket.company.name }}</p>
        <p
          v-if="ticket.requester?.email"
          class="flex gap-2"
        >
          <span
            class="i-lucide-mail mt-0.5 size-4 shrink-0 text-n-slate-11"
            aria-hidden="true"
          />
          <span class="min-w-0 break-all">{{ ticket.requester.email }}</span>
        </p>
        <p
          v-if="ticket.requester?.phone_number"
          class="flex gap-2"
        >
          <span
            class="i-lucide-phone mt-0.5 size-4 shrink-0 text-n-slate-11"
            aria-hidden="true"
          />
          {{ ticket.requester.phone_number }}
        </p>
      </div>
    </Panel>
    <slot />
    <Panel
      v-if="ticket.establishment"
      :title="t('PORTAL.STORE')"
      flat
    >
      <dl class="grid gap-3 text-sm">
        <div>
          <dt class="text-n-slate-11">{{ t('PORTAL.STORE') }}</dt>
          <dd>
            {{ ticket.establishment.store_code }} —
            {{ ticket.establishment.name }}
          </dd>
        </div>
        <div>
          <dt class="text-n-slate-11">{{ t('PORTAL.TAX_ID') }}</dt>
          <dd>{{ ticket.establishment.cnpj }}</dd>
        </div>
        <div>
          <dt class="text-n-slate-11">{{ t('PORTAL.ORGANIZATION') }}</dt>
          <dd>{{ ticket.establishment.legal_name }}</dd>
        </div>
        <div>
          <dt class="text-n-slate-11">{{ t('PORTAL.CLUSTER') }}</dt>
          <dd>{{ ticket.establishment.cluster }}</dd>
        </div>
      </dl>
    </Panel>
    <Panel
      v-if="ticket.permissions.view_notes"
      :title="t('JRC_SERVICE_DESK.TICKET.tabs.files')"
      flat
    >
      <p class="mb-3 text-xs text-n-slate-11">
        {{ t('JRC_SERVICE_DESK.DETAIL_REVIEW.files_help') }}
      </p>
      <TicketTimeline
        v-if="activeTab !== 'files'"
        :key="`${ticket.id}:${ticket.lock_version}:files`"
        :ticket="ticket"
        :revision="fileRevision"
        view="files"
        only-files
        compact
      />
      <Button
        v-else
        size="xs"
        variant="ghost"
        :label="t('JRC_SERVICE_DESK.DETAIL_REVIEW.files_open')"
        @click="$emit('tab', 'files')"
      />
    </Panel>
    <Panel
      v-if="ticket.permissions.view_history && activeTab !== 'history'"
      :title="t('JRC_SERVICE_DESK.DETAIL_REVIEW.status_history')"
      flat
    >
      <TicketTimeline
        :key="`${ticket.id}:${ticket.lock_version}:status`"
        :ticket="ticket"
        view="history"
        status-only
        compact
      />
      <Button
        class="mt-3"
        size="xs"
        color="slate"
        variant="ghost"
        :label="t('JRC_SERVICE_DESK.DETAIL_REVIEW.full_history')"
        @click="$emit('tab', 'history')"
      />
    </Panel>
  </aside>
</template>
