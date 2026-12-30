<script setup>
import { onBeforeUnmount, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import BrdSuite from './BrdSuite.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  unit: { type: [String, Number], required: true },
});
const { tm, rt } = useI18n();
const label = key => rt(tm('JRC_CONTACT_CENTER.OPERATOR_DESK')[key]);
const busy = ref(false);
const notice = ref('');
const session = ref('');
const request = new AbortController();
let timer;

async function close(reason = '') {
  clearTimeout(timer);
  const handle = session.value;
  session.value = '';
  notice.value = reason;
  if (!handle) return;
  try {
    await API.disconnectOperator(props.accountId, props.unit, handle);
  } catch {
    if (!session.value) notice.value = 'UNCONFIRMED';
  }
}
onBeforeUnmount(() => {
  request.abort();
  close();
});

function accepted(data) {
  return (
    data?.contract_version === 1 &&
    data.account_id === String(props.accountId) &&
    data.unit_id === props.unit &&
    Number.isInteger(data.expires_in) &&
    data.expires_in > 0 &&
    data.expires_in <= 300 &&
    typeof data.operator_session === 'string' &&
    /^[a-f0-9]{64}$/.test(data.operator_session)
  );
}

const errors = {
  OPERATOR_MFA_UNVERIFIED: 'MFA_UNVERIFIED',
  INVALID_REQUEST: 'REJECTED',
  INVALID_CREDENTIALS: 'REJECTED',
  RATE_LIMITED: 'TRY_LATER',
  TENANT_MISMATCH: 'WRONG_ACCOUNT',
};
async function connect(event) {
  if (busy.value || session.value) return;
  const form = event.currentTarget;
  if (!form.checkValidity()) return;
  const body = {
    unit_id: props.unit,
    password: form.elements.password.value,
    two_factor_code: form.elements.two_factor_code.value,
  };
  form.reset();
  notice.value = '';
  busy.value = true;
  const started = Date.now();
  try {
    const { data } = await API.connectOperator(
      props.accountId,
      body,
      request.signal
    );
    if (request.signal.aborted) return;
    if (!accepted(data)) {
      notice.value = 'UNAVAILABLE';
      return;
    }
    session.value = data.operator_session;
    const remaining = data.expires_in * 1000 - (Date.now() - started);
    timer = setTimeout(() => close('EXPIRED'), Math.max(0, remaining));
  } catch (error) {
    notice.value = errors[error.response?.data?.error] || 'UNAVAILABLE';
  } finally {
    busy.value = false;
  }
}
</script>

<template>
  <form
    v-if="!session"
    class="rounded-xl border border-n-weak bg-n-solid-2 p-5 text-sm text-n-slate-12"
    autocomplete="off"
    data-operator-login
    @submit.prevent="connect"
  >
    <h2 class="mb-2 flex items-center gap-2 text-base font-semibold">
      <span class="i-lucide-shield-check size-5 text-n-blue-11" />
      {{ label('PERSONAL') }}
    </h2>
    <p class="mb-4 text-n-slate-11">{{ label('SIGN_IN_HELP') }}</p>
    <fieldset class="flex flex-wrap items-end gap-3" :disabled="busy">
      <label class="grid w-full gap-1 font-medium sm:max-w-xs">
        {{ label('PASSWORD') }}
        <input
          class="mb-0 rounded-lg border border-n-weak bg-n-solid-1"
          name="password"
          type="password"
          autocomplete="off"
          required
        />
      </label>
      <label class="grid gap-1 font-medium">
        {{ label('TOTP') }}
        <input
          class="mb-0 rounded-lg border border-n-weak bg-n-solid-1"
          name="two_factor_code"
          type="password"
          inputmode="numeric"
          pattern="[0-9]{6}"
          maxlength="6"
          autocomplete="one-time-code"
          required
        />
      </label>
      <button
        type="submit"
        class="rounded-lg bg-n-blue-9 px-4 py-2.5 font-semibold text-white hover:bg-n-blue-10 disabled:opacity-60"
      >
        {{ label(busy ? 'CONNECTING' : 'SIGN_IN') }}
      </button>
    </fieldset>
    <p v-if="notice" role="alert" class="mb-0 mt-3 font-medium text-n-amber-11">
      {{ label(notice) }}
    </p>
    <p class="mb-0 mt-3 text-xs text-n-slate-11">{{ label('TOTP_HELP') }}</p>
  </form>
  <template v-else>
    <div
      class="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-n-weak bg-n-solid-2 px-4 py-2 text-sm"
    >
      <span
        class="flex items-center gap-2 font-medium text-n-teal-11"
        role="status"
      >
        <span class="i-lucide-shield-check size-5" />
        {{ label('SESSION_ACTIVE') }}
      </span>
      <button
        class="font-medium text-n-blue-11"
        type="button"
        data-disconnect
        @click="close()"
      >
        {{ label('DISCONNECT') }}
      </button>
    </div>
    <BrdSuite
      :account-id="accountId"
      resource="operator"
      :operator-unit="unit"
      :operator-session="session"
      @session-expired="close('EXPIRED')"
    />
  </template>
</template>
