<script setup>
import {
  computed,
  defineAsyncComponent,
  onBeforeUnmount,
  ref,
  watch,
} from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import LinkedContactMaster from './LinkedContactMaster.vue';
import RecordingTicketAction from './RecordingTicketAction.vue';
import RecordingAnalysis from './RecordingAnalysis.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  callSessionId: { type: [String, Number], required: true },
  callId: { type: String, required: true },
  recordingId: { type: [String, Number], default: null },
  operationalContextAllowed: { type: Boolean, default: false },
  analysisContextAllowed: { type: Boolean, default: false },
  timezone: { type: String, default: '' },
});
const RecordingRelationshipAction = defineAsyncComponent(
  () => import('./RecordingRelationshipAction.vue')
);
const RecordingCustomerRecords = defineAsyncComponent(
  () => import('./RecordingCustomerRecords.vue')
);
const RecordingCustomerLink = defineAsyncComponent(
  () => import('./RecordingCustomerLink.vue')
);
const { t, locale } = useI18n();
const labels = computed(() => ({
  TITLE: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.TITLE'),
  SOURCE: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.SOURCE'),
  LOADING: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.LOADING'),
  RESTRICTED: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.RESTRICTED'),
  ERROR: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.ERROR'),
  RETRY: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.RETRY'),
  QUEUE: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.QUEUE'),
  AGENT: t('JRC_CONTACT_CENTER.ACW_OPERATION.AGENT'),
  CONTACT: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.CONTACT'),
  COMPANY: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.COMPANY'),
  UNIT: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.UNIT'),
  UNKNOWN: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.UNKNOWN'),
  AMBIGUOUS: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.AMBIGUOUS'),
  UNLINKED: t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.UNLINKED'),
  NATIVE_MASTER_LIMIT: t(
    'JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.NATIVE_MASTER_LIMIT'
  ),
}));
const text = key => labels.value[key];
const call = ref(null);
const loading = ref(false);
const error = ref('');
const recordsRevision = ref(0);
let generation = 0;
const customer = computed(() => call.value?.customer);
const linked = computed(() => {
  const value = customer.value;
  return (
    props.operationalContextAllowed &&
    call.value?.contact_id &&
    value?.status === 'identified' &&
    value.ambiguous === false &&
    value.contacts?.length === 1 &&
    String(value.contacts[0].id) === String(call.value.contact_id)
  );
});
const contact = computed(() =>
  linked.value ? customer.value.contacts[0] : null
);
const unit = computed(() => {
  const value = customer.value?.unit;
  return linked.value &&
    String(customer.value.directory?.contact_id) ===
      String(call.value.contact_id) &&
    value?.id != null &&
    call.value.current_unit_id != null &&
    String(value.id) === String(call.value.current_unit_id)
    ? value
    : null;
});
const sourceTime = value => {
  if (
    typeof value !== 'string' ||
    !value ||
    !Number.isFinite(Date.parse(value))
  )
    return null;
  if (!props.timezone) return value;
  try {
    return new Intl.DateTimeFormat(
      (locale?.value || 'pt-BR').replaceAll('_', '-'),
      {
        timeZone: props.timezone,
        dateStyle: 'short',
        timeStyle: 'short',
      }
    ).format(new Date(value));
  } catch (failure) {
    if (failure instanceof RangeError) return value;
    throw failure;
  }
};
const state = computed(() => {
  if (customer.value?.status === 'restricted') return 'RESTRICTED';
  if (customer.value?.ambiguous) return 'AMBIGUOUS';
  return 'UNLINKED';
});
async function load() {
  generation += 1;
  const own = generation;
  const account = String(props.accountId);
  const session = String(props.callSessionId);
  const external = props.callId;
  call.value = null;
  error.value = '';
  loading.value = false;
  if (!props.operationalContextAllowed) {
    error.value = 'RESTRICTED';
    return;
  }
  loading.value = true;
  try {
    const { data } = await API.call(account, session);
    if (own !== generation) return;
    if (
      String(data.account_id) !== account ||
      String(data.item?.id) !== session ||
      data.item?.external_session_id !== external
    )
      throw new Error('native_call_context_identity_mismatch');
    call.value = data.item;
  } catch (failure) {
    if (own !== generation) return;
    error.value = [401, 403, 404].includes(failure.response?.status)
      ? 'RESTRICTED'
      : 'ERROR';
  } finally {
    if (own === generation) loading.value = false;
  }
}
watch(
  () => [
    props.accountId,
    props.callSessionId,
    props.callId,
    props.operationalContextAllowed,
  ],
  load,
  { immediate: true, flush: 'pre' }
);
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <section
    class="min-w-0 space-y-3 rounded-lg border border-n-blue-6 p-3 text-n-slate-12"
    data-recording-call-context
  >
    <h3 class="font-semibold">{{ text('TITLE') }}</h3>
    <p class="text-xs text-n-slate-11">{{ text('SOURCE') }}</p>
    <p v-if="loading" role="status">{{ text('LOADING') }}</p>
    <div v-else-if="error" class="space-y-2">
      <p role="alert" class="text-n-ruby-11">{{ text(error) }}</p>
      <button
        v-if="operationalContextAllowed"
        type="button"
        class="rounded-lg border border-n-weak px-3 py-2"
        data-recording-context-retry
        @click="load"
      >
        {{ text('RETRY') }}
      </button>
    </div>
    <template v-else-if="call">
      <p class="text-xs text-n-slate-11" data-recording-context-call-source>
        {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.CALL_SOURCE_METADATA') }}
      </p>
      <dl class="grid min-w-0 grid-cols-1 gap-3 sm:grid-cols-2">
        <div class="min-w-0">
          <dt class="text-xs text-n-slate-11">{{ text('QUEUE') }}</dt>
          <dd class="break-words">{{ call.queue?.name || text('UNKNOWN') }}</dd>
        </div>
        <div class="min-w-0">
          <dt class="text-xs text-n-slate-11">{{ text('AGENT') }}</dt>
          <dd class="break-words" data-recording-context-agent>
            {{ call.attendant?.name || text('UNKNOWN') }}
          </dd>
        </div>
        <div v-if="unit" class="min-w-0" data-recording-context-unit-origin>
          <dt class="text-xs text-n-slate-11">{{ text('UNIT') }}</dt>
          <dd class="break-words">
            <span data-recording-context-unit>{{
              unit.name || text('UNKNOWN')
            }}</span>
            <dl class="mt-1 space-y-1 text-xs text-n-slate-11">
              <div class="flex min-w-0 flex-wrap gap-x-1">
                <dt>{{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.ORIGIN') }}</dt>
                <dd class="break-words">
                  {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.UNIT_ORIGIN') }}
                </dd>
              </div>
              <div class="flex min-w-0 flex-wrap gap-x-1">
                <dt>
                  {{
                    t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.SOURCE_UPDATED')
                  }}
                </dt>
                <dd class="break-words">
                  <time
                    v-if="sourceTime(unit.updated_at)"
                    :datetime="unit.updated_at"
                    data-recording-context-unit-updated
                    >{{ sourceTime(unit.updated_at) }}</time
                  >
                  <span v-else>{{ text('UNKNOWN') }}</span>
                </dd>
              </div>
              <div class="flex min-w-0 flex-wrap gap-x-1">
                <dt>
                  {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.SOURCE_STATUS') }}
                </dt>
                <dd class="break-words">
                  {{
                    unit.status === 'active'
                      ? t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.UNIT_ACTIVE')
                      : unit.status === 'inactive'
                        ? t(
                            'JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.UNIT_INACTIVE'
                          )
                        : text('UNKNOWN')
                  }}
                </dd>
              </div>
            </dl>
          </dd>
        </div>
        <div class="min-w-0">
          <dt class="text-xs text-n-slate-11">{{ text('CONTACT') }}</dt>
          <dd class="break-words" data-recording-context-contact>
            {{ contact?.name || text('UNKNOWN') }}
          </dd>
          <dd
            v-if="contact"
            class="mt-2 space-y-1 text-xs text-n-slate-11"
            data-recording-context-contact-origin
          >
            <dl class="space-y-1">
              <div class="flex min-w-0 flex-wrap gap-x-1">
                <dt>{{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.ORIGIN') }}</dt>
                <dd class="break-words">
                  {{
                    t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.CONTACT_ORIGIN')
                  }}
                </dd>
              </div>
              <div class="flex min-w-0 flex-wrap gap-x-1">
                <dt>
                  {{
                    t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.SOURCE_UPDATED')
                  }}
                </dt>
                <dd class="break-words">
                  <time
                    v-if="sourceTime(contact.updated_at)"
                    :datetime="contact.updated_at"
                    data-recording-context-contact-updated
                  >
                    {{ sourceTime(contact.updated_at) }}
                  </time>
                  <span v-else>{{ text('UNKNOWN') }}</span>
                </dd>
              </div>
              <div class="flex min-w-0 flex-wrap gap-x-1">
                <dt>
                  {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.SOURCE_STATUS') }}
                </dt>
                <dd class="break-words">
                  {{
                    customer.identity_source === 'call_contact_link'
                      ? t(
                          'JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.CONFIRMED_LINK'
                        )
                      : text('UNKNOWN')
                  }}
                </dd>
              </div>
            </dl>
          </dd>
        </div>
        <div class="min-w-0">
          <dt class="text-xs text-n-slate-11">{{ text('COMPANY') }}</dt>
          <dd class="break-words" data-recording-context-company>
            {{ contact?.company?.name || text('UNKNOWN') }}
          </dd>
          <dd
            v-if="contact?.company"
            class="mt-2 space-y-1 text-xs text-n-slate-11"
            data-recording-context-company-origin
          >
            <dl class="space-y-1">
              <div class="flex min-w-0 flex-wrap gap-x-1">
                <dt>{{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.ORIGIN') }}</dt>
                <dd class="break-words">
                  {{
                    t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.COMPANY_ORIGIN')
                  }}
                </dd>
              </div>
              <div class="flex min-w-0 flex-wrap gap-x-1">
                <dt>
                  {{
                    t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.SOURCE_UPDATED')
                  }}
                </dt>
                <dd class="break-words">
                  <time
                    v-if="sourceTime(contact.company.updated_at)"
                    :datetime="contact.company.updated_at"
                    data-recording-context-company-updated
                  >
                    {{ sourceTime(contact.company.updated_at) }}
                  </time>
                  <span v-else>{{ text('UNKNOWN') }}</span>
                </dd>
              </div>
              <div class="flex min-w-0 flex-wrap gap-x-1">
                <dt>
                  {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.SOURCE_STATUS') }}
                </dt>
                <dd class="break-words">
                  {{
                    typeof contact.company.active === 'boolean'
                      ? t(
                          contact.company.active
                            ? 'JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.COMPANY_ACTIVE'
                            : 'JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.COMPANY_INACTIVE'
                        )
                      : text('UNKNOWN')
                  }}
                </dd>
              </div>
            </dl>
          </dd>
        </div>
      </dl>
      <p v-if="!linked" role="status" data-recording-context-identity>
        {{ text(state) }}
      </p>
      <RecordingCustomerLink
        v-if="!call.contact_id && recordingId && operationalContextAllowed"
        :key="`customer-link-${accountId}-${recordingId}-${callSessionId}`"
        :account-id="accountId"
        :recording-id="recordingId"
        :call-session-id="callSessionId"
        :call-id="callId"
        :enabled="operationalContextAllowed"
        @updated="load"
      />
      <LinkedContactMaster
        v-if="linked"
        :key="`${accountId}-${callSessionId}`"
        :account-id="accountId"
        :call="call"
        :customer="customer"
        :enabled="operationalContextAllowed"
        show-history
        @updated="load"
      />
      <details
        v-if="
          linked &&
          String(customer.directory?.contact_id) === String(call.contact_id)
        "
        class="min-w-0 rounded-lg border border-n-weak p-3 text-sm"
        data-recording-context-indicator-criteria
      >
        <summary class="cursor-pointer font-medium">
          {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.INDICATOR_CRITERIA') }}
        </summary>
        <div class="mt-2 space-y-2 break-words">
          <p>
            {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.INDICATOR_WINDOW') }}
          </p>
          <p>
            {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.INDICATOR_AUTHORITY') }}
          </p>
          <ul class="list-disc space-y-1 pl-5">
            <li>
              {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.INDICATOR_CRM') }}
            </li>
            <li>
              {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.INDICATOR_VALUES') }}
            </li>
            <li>
              {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.INDICATOR_RENEWAL') }}
            </li>
            <li>
              {{ t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.INDICATOR_SD') }}
            </li>
            <li>
              {{
                t('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.INDICATOR_PROJECTS')
              }}
            </li>
          </ul>
        </div>
      </details>
      <RecordingCustomerRecords
        v-if="
          linked &&
          String(customer.directory?.contact_id) === String(call.contact_id)
        "
        :key="`customer-records-${accountId}-${callSessionId}-${call.contact_id}`"
        :account-id="accountId"
        :contact-id="call.contact_id"
        :call-session-id="callSessionId"
        :call-id="callId"
        :enabled="operationalContextAllowed"
        :revision="recordsRevision"
      />
      <RecordingTicketAction
        v-if="linked && recordingId"
        :key="`${accountId}-${recordingId}-${callSessionId}`"
        :account-id="accountId"
        :recording-id="recordingId"
        :call-session-id="callSessionId"
        :call-id="callId"
        :contact-id="call.contact_id"
        :enabled="operationalContextAllowed"
      />
      <RecordingRelationshipAction
        v-if="linked && recordingId"
        :key="`relationship-${accountId}-${recordingId}-${callSessionId}`"
        :account-id="accountId"
        :recording-id="recordingId"
        :call-session-id="callSessionId"
        :call-id="callId"
        :contact-id="call.contact_id"
        :enabled="operationalContextAllowed"
        @changed="recordsRevision += 1"
      />
      <p class="text-xs text-n-slate-11">{{ text('NATIVE_MASTER_LIMIT') }}</p>
    </template>
    <RecordingAnalysis
      v-if="analysisContextAllowed && recordingId"
      :key="`nico-context-${accountId}-${recordingId}-${callSessionId}-${callId}`"
      :account-id="accountId"
      :recording-id="recordingId"
      context-only
      data-recording-context-nico
    />
  </section>
</template>
