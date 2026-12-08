<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import Icon from 'next/icon/Icon.vue';
import ApprovalStatus from './ApprovalStatus.vue';
import { scopeLabel } from './model';
defineProps({
  rows: { type: Array, required: true },
  request: { type: Object, default: null },
  context: { type: Object, default: null },
  loading: Boolean,
  showDetail: Boolean,
  requested: Boolean,
  canViewRules: Boolean,
});
const emit = defineEmits(['select', 'back', 'viewRules']);
const { t, te, locale } = useI18n();
const moduleLabel = key => {
  const label = `JRC_APPROVALS.workspace.modules.${key}`;
  return te(label) ? t(label) : t('JRC_APPROVALS.workspace.modules.other');
};
const dateOptions = computed(() => ({
  dateStyle: 'short',
  timeStyle: 'short',
}));
const date = value =>
  value
    ? new Intl.DateTimeFormat(
        locale.value.replaceAll('_', '-'),
        dateOptions.value
      ).format(new Date(value))
    : '—';
</script>

<template>
  <div
    class="grid min-w-0 gap-4"
    data-approval-workspace
  >
    <section
      class="min-w-0 overflow-x-auto rounded-xl border border-n-weak bg-n-solid-1"
      :class="showDetail ? 'hidden' : ''"
      :aria-label="t('JRC_APPROVALS.workspace.queue')"
    >
      <table class="w-full min-w-[19rem] text-left text-sm">
        <thead class="bg-n-alpha-2 text-xs font-semibold text-n-slate-11">
          <tr>
            <th
              scope="col"
              class="px-4 py-3"
            >
              {{ t('JRC_APPROVALS.request') }}
            </th>
            <th
              scope="col"
              class="hidden px-4 py-3 md:table-cell"
            >
              {{ t('JRC_APPROVALS.workspace.origin') }}
            </th>
            <th
              scope="col"
              class="hidden px-4 py-3 md:table-cell"
            >
              {{ t('JRC_APPROVALS.workspace.requestedAt') }}
            </th>
            <th
              scope="col"
              class="px-4 py-3"
            >
              {{ t('JRC_APPROVALS.state') }}
            </th>
            <th
              scope="col"
              class="px-4 py-3 text-right"
            >
              {{ t('JRC_APPROVALS.actions') }}
            </th>
          </tr>
        </thead>
        <tbody class="divide-y divide-n-weak">
          <tr
            v-for="row in rows"
            :key="row.id"
            :class="
              request?.id === row.id ? 'bg-n-blue-2' : 'hover:bg-n-alpha-2'
            "
          >
            <td class="px-4 py-3">
              <p class="break-words font-semibold">
                {{ row.policy_name || t('JRC_APPROVALS.request') }} · #{{
                  row.id
                }}
              </p>
              <p
                v-if="row.requester_name"
                class="mt-0.5 break-words text-xs text-n-slate-11"
              >
                {{ row.requester_name }}
              </p>
              <p class="mt-0.5 text-xs text-n-slate-11 md:hidden">
                {{ date(row.created_at) }}
              </p>
            </td>
            <td class="hidden px-4 py-3 md:table-cell">
              {{ moduleLabel(row.module_key)
              }}<span v-if="row.resource_id"> · #{{ row.resource_id }}</span>
              <p class="mt-0.5 text-xs text-n-slate-11">
                {{ scopeLabel(context, row) || t('JRC_APPROVALS.groupScope') }}
              </p>
            </td>
            <td
              class="hidden whitespace-nowrap px-4 py-3 text-n-slate-11 md:table-cell"
            >
              {{ date(row.created_at) }}
            </td>
            <td class="px-4 py-3"><ApprovalStatus :state="row.state" /></td>
            <td class="px-4 py-3 text-right">
              <button
                type="button"
                class="rounded-md px-2 py-1 font-medium text-n-blue-11 hover:bg-n-alpha-2 focus-visible:outline-blue-500"
                :aria-pressed="request?.id === row.id"
                :disabled="loading"
                :data-approval-request="row.id"
                @click="emit('select', row.id)"
              >
                {{ t('JRC_APPROVALS.open') }}
              </button>
            </td>
          </tr>
          <tr v-if="!rows.length && !loading">
            <td
              colspan="5"
              class="px-4 py-12 text-center"
            >
              <Icon
                icon="i-lucide-file-text"
                class="mx-auto size-9 text-n-slate-10"
              />
              <p class="mt-3 font-semibold">
                {{
                  requested
                    ? t('JRC_APPROVALS.workspace.noOwnRequests')
                    : t('JRC_APPROVALS.empty')
                }}
              </p>
              <button
                v-if="requested && canViewRules"
                type="button"
                class="mt-4 rounded-lg border border-n-blue-7 px-3 py-2 font-medium text-n-blue-11 hover:bg-n-blue-2"
                @click="emit('viewRules')"
              >
                {{ t('JRC_APPROVALS.workspace.viewRules') }}
              </button>
            </td>
          </tr>
        </tbody>
      </table>
    </section>
    <section
      v-if="showDetail"
      class="min-w-0 rounded-xl border border-n-weak bg-n-solid-1 p-4 sm:p-5"
      :aria-label="t('JRC_APPROVALS.workspace.detail')"
    >
      <button
        type="button"
        class="mb-4 inline-flex items-center gap-2 rounded-lg px-2 py-1 text-sm text-n-blue-11 hover:bg-n-alpha-2"
        @click="emit('back')"
      >
        <Icon
          icon="i-lucide-arrow-left"
          class="size-4"
        />
        {{ t('JRC_APPROVALS.workspace.backToQueue') }}
      </button>
      <slot
        v-if="request"
        name="detail"
      />
    </section>
  </div>
</template>
