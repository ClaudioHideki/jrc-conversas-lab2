<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

const props = defineProps({
  resource: { type: String, required: true },
  record: { type: Object, required: true },
  canConfigure: { type: Boolean, default: false },
  canManageTeams: { type: Boolean, default: false },
  canManageSupervision: { type: Boolean, default: false },
});
const { t } = useI18n();
const validCount = value => Number.isSafeInteger(value) && value >= 0;
const entries = computed(() => {
  const rows = [];
  const addCount = (field, label) => {
    if (validCount(props.record[field]))
      rows.push({ field, label, value: props.record[field] });
  };
  if (!props.canConfigure) return rows;
  if (props.resource === 'queues') {
    addCount(
      'local_participation_count',
      t('JRC_CONTACT_CENTER.NATIVE_PABX.MEMBERSHIPS')
    );
    addCount(
      'local_supervision_count',
      t('JRC_CONTACT_CENTER.ADMIN.SUPERVISES')
    );
  }
  if (props.resource === 'teams') {
    if (props.canManageSupervision)
      addCount(
        'linked_queue_count',
        t('JRC_CONTACT_CENTER_TEAMS.LINKED_COUNT')
      );
    if (props.canManageTeams)
      addCount(
        'native_member_count',
        t('JRC_CONTACT_CENTER.ADMIN.TEAM_MEMBERS')
      );
    if (
      props.canManageSupervision &&
      validCount(props.record.additional_supervisor_count)
    ) {
      rows.push({
        field: 'primary_supervisor',
        label: t('JRC_CONTACT_CENTER.TEAM_SUPERVISION.PRIMARY'),
        value:
          typeof props.record.primary_supervisor === 'string' &&
          props.record.primary_supervisor
            ? props.record.primary_supervisor
            : t('JRC_CONTACT_CENTER.TEAM_SUPERVISION.NONE'),
      });
      addCount(
        'additional_supervisor_count',
        t('JRC_CONTACT_CENTER.TEAM_SUPERVISION.ADDITIONAL')
      );
    }
  }
  return rows;
});
</script>

<template>
  <div class="min-w-0" data-team-queue-summary>
    <dl
      v-if="entries.length"
      class="mt-2 grid min-w-0 gap-2 text-sm text-n-slate-11 sm:grid-cols-2"
    >
      <div v-for="entry in entries" :key="entry.field" class="min-w-0">
        <dt class="break-words font-medium">
          {{ entry.label }}
        </dt>
        <dd class="break-words" :data-summary-field="entry.field">
          {{ entry.value }}
        </dd>
      </div>
    </dl>
  </div>
</template>
