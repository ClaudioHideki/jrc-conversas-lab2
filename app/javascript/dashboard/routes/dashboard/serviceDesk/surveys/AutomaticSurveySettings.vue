<script setup>
import { computed, reactive, ref, toRef, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/serviceDeskSatisfaction';
import { useOperationalScope } from '../composables/useOperationalScope';
import { assertEnvelope } from '../helpers/operationalRules.mjs';
import CompanyPicker from '../../jrcCustomers/components/CompanyPicker.vue';

const props = defineProps({ unitId: { type: String, required: true } });
const { t } = useI18n();
const copy = (key, values) =>
  t(`JRC_SERVICE_DESK.AUTOMATIC_SURVEY.${key}`, values);
const scope = useOperationalScope(
  toRef(props, 'unitId'),
  context => context.capabilities?.surveys?.configure === true
);
const config = ref(null);
const busy = ref(false);
const feedback = ref('');
const companyId = ref(null);
const policy = ref(null);
const ticketId = ref('');
const links = ref(null);
const form = reactive({
  enabled: false,
  definition_id: '',
  channel: 'email',
  inbox_ids: {},
  version: 0,
});
const channels = [
  { value: 'email', label: 'E-mail' },
  { value: 'whatsapp', label: 'WhatsApp' },
];
const visibleChannels = computed(() =>
  channels.filter(
    channel => form.channel === 'auto' || channel.value === form.channel
  )
);

function fill(data) {
  config.value = data;
  Object.assign(form, {
    enabled: data.enabled,
    definition_id: data.definition_id || '',
    channel: data.channel,
    inbox_ids: { ...data.inbox_ids },
    version: data.version,
  });
}

async function request(action, apply, success = '') {
  const lease = scope.begin();
  if (!lease) return;
  busy.value = true;
  feedback.value = '';
  try {
    const data = await action(
      lease.context.account_id,
      lease.unit,
      lease.signal
    );
    if (scope.live(lease)) {
      apply(data, lease);
      feedback.value = success;
    }
  } catch {
    if (scope.live(lease)) feedback.value = copy('error');
  } finally {
    if (scope.live(lease)) busy.value = false;
  }
}

const applySettings = (data, lease) =>
  fill(assertEnvelope(data, lease.context, lease.unit));
const load = () => request(API.automaticSettings, applySettings);
const save = () =>
  request(
    (account, unit, signal) => API.saveAutomatic(account, unit, form, signal),
    applySettings,
    copy('saved')
  );
const readPolicy = () =>
  request(
    (account, unit, signal) =>
      API.companyPolicy(account, unit, companyId.value, signal),
    data => {
      policy.value = {
        transactional: data.transactional,
        approval_reference: data.approval_reference,
      };
    }
  );
const savePolicy = () =>
  request(
    (account, unit, signal) =>
      API.saveCompanyPolicy(
        account,
        unit,
        companyId.value,
        policy.value,
        signal
      ),
    () => {},
    copy('policy_saved')
  );
const loadLinks = () =>
  request(
    (account, unit, signal) =>
      API.automaticLinks(account, unit, ticketId.value, signal),
    data => {
      links.value = data.items;
    }
  );
const revoke = row =>
  request(
    (account, unit, signal) =>
      API.revokeAutomaticLink(account, unit, row.id, signal),
    () => {
      row.revoked = true;
    },
    copy('revoked')
  );
const retry = row =>
  request(
    (account, unit, signal) =>
      API.retryAutomaticLink(account, unit, row.id, signal),
    () => {
      row.retryable = false;
    },
    copy('requeued')
  );

watch(companyId, value => {
  policy.value = null;
  if (value) readPolicy();
});
watch(
  [scope.identity, () => props.unitId],
  () => {
    config.value = null;
    links.value = null;
    companyId.value = null;
    policy.value = null;
    busy.value = false;
    load();
  },
  { immediate: true }
);
</script>

<template>
  <section class="grid gap-4">
    <div class="rounded-xl border border-n-weak bg-n-solid-1 p-5">
      <h3 class="m-0 text-lg font-semibold">{{ copy('title') }}</h3>
      <p class="mb-4 mt-1 text-sm text-n-slate-11">
        {{ copy('description') }}
      </p>
      <p
        v-if="busy && !config"
        role="status"
      >
        {{ copy('loading') }}
      </p>
      <button
        v-else-if="!config"
        type="button"
        class="text-n-blue-11"
        @click="load"
      >
        {{ copy('retry') }}
      </button>
      <form
        v-if="config"
        class="grid max-w-2xl gap-4"
        @submit.prevent="save"
      >
        <label class="flex items-center gap-2 text-sm font-medium">
          <input
            v-model="form.enabled"
            type="checkbox"
            :disabled="busy || (!config.automation_enabled && !form.enabled)"
          />
          {{ copy('enable') }}
        </label>
        <p
          v-if="!config.automation_enabled"
          class="m-0 text-sm text-n-slate-11"
        >
          {{ copy('global_off') }}
        </p>
        <div class="grid gap-4 sm:grid-cols-2">
          <label class="grid gap-1 text-sm">
            {{ copy('model') }}
            <select
              v-model="form.definition_id"
              :disabled="busy"
              class="rounded-lg border border-n-weak bg-n-solid-1 p-2"
            >
              <option value="">{{ copy('csat') }}</option>
              <option
                v-for="model in config.models"
                :key="model.id"
                :value="model.id"
              >
                {{ model.name }} · {{ model.kind.toUpperCase() }}
              </option>
            </select>
          </label>
          <label class="grid gap-1 text-sm">
            {{ copy('channel') }}
            <select
              v-model="form.channel"
              :disabled="busy"
              class="rounded-lg border border-n-weak bg-n-solid-1 p-2"
            >
              <option
                v-for="channel in channels"
                :key="channel.value"
                :value="channel.value"
              >
                {{ channel.label }}
              </option>
              <option value="auto">{{ copy('automatic') }}</option>
            </select>
          </label>
          <label
            v-for="channel in visibleChannels"
            :key="channel.value"
            class="grid gap-1 text-sm"
          >
            {{ copy('inbox', { channel: channel.label }) }}
            <select
              v-model="form.inbox_ids[channel.value]"
              :disabled="busy"
              :required="form.enabled && form.channel !== 'auto'"
              class="rounded-lg border border-n-weak bg-n-solid-1 p-2"
            >
              <option :value="undefined">{{ copy('select_inbox') }}</option>
              <option
                v-for="inbox in config.inboxes.filter(
                  item => item.channel === channel.value
                )"
                :key="inbox.id"
                :value="inbox.id"
              >
                {{ inbox.name }}
              </option>
            </select>
          </label>
        </div>
        <button
          type="submit"
          :disabled="busy"
          class="w-fit rounded-lg bg-n-blue-9 px-4 py-2 text-sm font-semibold text-white disabled:opacity-50"
        >
          {{ copy('save') }}
        </button>
      </form>
      <p
        v-if="feedback"
        role="status"
        class="mb-0 mt-3 text-sm"
      >
        {{ feedback }}
      </p>
    </div>

    <details
      v-if="config"
      class="rounded-xl border border-n-weak bg-n-solid-1 p-4"
    >
      <summary class="cursor-pointer text-sm font-semibold">
        {{ copy('company') }}
      </summary>
      <div class="mt-3 grid max-w-xl gap-3">
        <CompanyPicker
          v-model="companyId"
          :disabled="busy"
          hide-search-when-selected
        />
        <form
          v-if="policy"
          class="grid gap-3"
          @submit.prevent="savePolicy"
        >
          <label class="flex items-center gap-2 text-sm">
            <input
              v-model="policy.transactional"
              type="checkbox"
              :disabled="busy"
            />
            {{ copy('company_enable') }}
          </label>
          <label class="grid gap-1 text-sm">
            {{ copy('reference') }}
            <input
              v-model="policy.approval_reference"
              :required="policy.transactional"
              maxlength="240"
              :disabled="busy"
              class="rounded-lg border border-n-weak bg-n-solid-1 p-2"
            />
          </label>
          <button
            :disabled="busy"
            class="w-fit rounded-lg border border-n-weak px-4 py-2 text-sm text-n-blue-11"
            type="submit"
          >
            {{ copy('save_policy') }}
          </button>
        </form>
      </div>
    </details>

    <details
      v-if="config"
      class="rounded-xl border border-n-weak bg-n-solid-1 p-4"
    >
      <summary class="cursor-pointer text-sm font-semibold">
        {{ copy('manage_links') }}
      </summary>
      <form
        class="mt-3 flex flex-wrap items-end gap-3"
        @submit.prevent="loadLinks"
      >
        <label class="grid gap-1 text-sm">
          {{ copy('ticket_number') }}
          <input
            v-model="ticketId"
            inputmode="numeric"
            pattern="[0-9]*"
            class="rounded-lg border border-n-weak bg-n-solid-1 p-2"
          />
        </label>
        <button
          type="submit"
          :disabled="busy"
          class="rounded-lg border border-n-weak px-4 py-2 text-sm text-n-blue-11"
        >
          {{ copy('search_links') }}
        </button>
      </form>
      <p
        v-if="links && !links.length"
        class="mb-0 mt-3 text-sm text-n-slate-11"
      >
        {{ copy('no_links') }}
      </p>
      <ul
        v-else-if="links"
        class="mt-3 grid list-none gap-2 p-0"
      >
        <li
          v-for="row in links"
          :key="row.id"
          class="flex items-center justify-between border-t border-n-weak pt-2 text-sm"
        >
          <span>
            {{ copy('link_label', { ticket: row.ticket_id, survey: row.id }) }}
          </span>
          <span v-if="row.revoked">{{ copy('revoked_label') }}</span>
          <div
            v-else
            class="flex gap-3"
          >
            <button
              v-if="row.retryable"
              type="button"
              :disabled="busy"
              class="font-medium text-n-blue-11"
              @click="retry(row)"
            >
              {{ copy('retry_send') }}
            </button>
            <button
              type="button"
              :disabled="busy"
              class="font-medium text-n-ruby-11"
              @click="revoke(row)"
            >
              {{ copy('revoke') }}
            </button>
          </div>
        </li>
      </ul>
    </details>
  </section>
</template>
