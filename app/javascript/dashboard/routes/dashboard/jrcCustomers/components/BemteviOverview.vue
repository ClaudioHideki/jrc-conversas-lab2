<script setup>
import { BEMTEVI as T } from '../copy';

defineProps({
  connections: { type: Array, required: true },
});

const currency = new Intl.NumberFormat('pt-BR', {
  style: 'currency',
  currency: 'BRL',
});
const dateTime = new Intl.DateTimeFormat('pt-BR', {
  dateStyle: 'short',
  timeStyle: 'short',
});
const money = cents => (cents == null ? '—' : currency.format(cents / 100));
const date = value => (value ? value.split('-').reverse().join('/') : '—');
const billStatus = (bill, referenceDate) => {
  if (bill.status === 'paid') return 'paid';
  return referenceDate && bill.due_on < referenceDate ? 'overdue' : 'open';
};
const addressLine = address =>
  [
    address.street,
    address.number,
    address.complement,
    address.district,
    address.city || (address.city_code && T.cityCode(address.city_code)),
    address.state || (address.state_code && T.stateCode(address.state_code)),
    address.post_code,
  ]
    .filter(Boolean)
    .join(', ');
</script>

<template>
  <section
    class="mt-5 space-y-4 rounded-xl border border-n-weak bg-n-solid-1 p-4"
    :aria-label="T.title"
  >
    <h2 class="font-semibold text-n-slate-12">{{ T.title }}</h2>
    <article
      v-for="connection in connections"
      :key="connection.unit_id"
      class="space-y-4 border-t border-n-weak pt-4 text-sm text-n-slate-12"
    >
      <div class="flex flex-wrap items-center justify-between gap-2">
        <h3 class="font-semibold">{{ connection.unit }}</h3>
        <p class="text-n-slate-11">
          {{
            connection.synced_at
              ? T.syncedAt(dateTime.format(new Date(connection.synced_at)))
              : T.waiting
          }}
        </p>
      </div>
      <p
        v-if="connection.sync_state === 'failed'"
        role="status"
        class="rounded-md bg-n-ruby-2 p-2 text-n-ruby-11"
      >
        {{ connection.synced_at ? T.failedPrevious : T.failed }}
      </p>
      <p
        v-else-if="connection.stale || T.states[connection.sync_state]"
        role="status"
        class="rounded-md bg-n-amber-2 p-2 text-n-amber-11"
      >
        {{ connection.stale ? T.stale : T.states[connection.sync_state] }}
      </p>
      <template v-if="connection.link_state === 'linked'">
        <dl class="grid gap-2 sm:grid-cols-3">
          <div>
            <dt class="text-n-slate-11">{{ T.customerCode }}</dt>
            <dd>{{ connection.customer_code }}</dd>
          </div>
          <div>
            <dt class="text-n-slate-11">{{ T.taxId }}</dt>
            <dd>{{ connection.cnpj }}</dd>
          </div>
          <div v-if="connection.details.name">
            <dt class="text-n-slate-11">{{ T.customerName }}</dt>
            <dd>{{ connection.details.name }}</dd>
          </div>
        </dl>
        <div class="grid gap-3 sm:grid-cols-3">
          <div>
            <h4 class="font-semibold">{{ T.emails }}</h4>
            <ul
              v-if="connection.details.emails.length"
              class="break-words"
            >
              <li
                v-for="email in connection.details.emails"
                :key="email"
              >
                {{ email }}
              </li>
            </ul>
            <p
              v-else
              class="text-n-slate-11"
            >
              {{ T.empty }}
            </p>
          </div>
          <div>
            <h4 class="font-semibold">{{ T.phones }}</h4>
            <ul v-if="connection.details.phones.length">
              <li
                v-for="phone in connection.details.phones"
                :key="phone"
              >
                {{ phone }}
              </li>
            </ul>
            <p
              v-else
              class="text-n-slate-11"
            >
              {{ T.empty }}
            </p>
          </div>
          <div>
            <h4 class="font-semibold">{{ T.addresses }}</h4>
            <ul v-if="connection.details.addresses.length">
              <li
                v-for="(address, index) in connection.details.addresses"
                :key="index"
              >
                {{ addressLine(address) }}
              </li>
            </ul>
            <p
              v-else
              class="text-n-slate-11"
            >
              {{ T.empty }}
            </p>
          </div>
        </div>
        <div>
          <h4 class="font-semibold">{{ T.plans }}</h4>
          <div
            v-if="connection.details.plans.length"
            class="overflow-x-auto"
          >
            <table class="mt-2 w-full text-left">
              <thead class="bg-n-slate-2">
                <tr>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.code }}
                  </th>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.name }}
                  </th>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.price }}
                  </th>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.activation }}
                  </th>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.deactivation }}
                  </th>
                </tr>
              </thead>
              <tbody>
                <tr
                  v-for="(plan, index) in connection.details.plans"
                  :key="index"
                  class="border-b border-n-weak"
                >
                  <td class="p-2">{{ plan.code }}</td>
                  <td class="p-2">{{ plan.name || '—' }}</td>
                  <td class="p-2">{{ money(plan.price_cents) }}</td>
                  <td class="p-2">{{ date(plan.activated_on) }}</td>
                  <td class="p-2">{{ date(plan.deactivated_on) }}</td>
                </tr>
              </tbody>
            </table>
          </div>
          <p
            v-else
            class="text-n-slate-11"
          >
            {{ T.noPlans }}
          </p>
        </div>
        <div>
          <h4 class="font-semibold">{{ T.bills }}</h4>
          <p
            v-if="!connection.details.paid_bills_synced"
            class="text-n-slate-11"
          >
            {{ T.extendedPending }}
          </p>
          <div
            v-if="connection.details.bills.length"
            class="overflow-x-auto"
          >
            <p class="mt-1 text-n-slate-11">
              {{
                T.billTotal(
                  connection.details.bills.length,
                  money(
                    connection.details.bills.reduce(
                      (sum, bill) =>
                        bill.status === 'paid' ? sum : sum + bill.amount_cents,
                      0
                    )
                  )
                )
              }}
            </p>
            <table class="mt-2 w-full text-left">
              <thead class="bg-n-slate-2">
                <tr>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.code }}
                  </th>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.due }}
                  </th>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.amount }}
                  </th>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.billStatus }}
                  </th>
                  <th
                    scope="col"
                    class="p-2"
                  >
                    {{ T.plans }}
                  </th>
                </tr>
              </thead>
              <tbody>
                <tr
                  v-for="bill in connection.details.bills"
                  :key="[bill.code, bill.due_on, bill.amount_cents].join('/')"
                  class="border-b border-n-weak"
                >
                  <td class="p-2">{{ bill.code }}</td>
                  <td class="p-2">{{ date(bill.due_on) }}</td>
                  <td class="p-2">{{ money(bill.amount_cents) }}</td>
                  <td class="p-2">
                    {{
                      T.billStates[billStatus(bill, connection.reference_date)]
                    }}
                  </td>
                  <td class="p-2">
                    {{
                      bill.plans
                        .map(plan =>
                          plan.name
                            ? T.billPlan(plan.code, plan.name)
                            : plan.code
                        )
                        .join(', ') || '—'
                    }}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
          <p
            v-else
            class="text-n-slate-11"
          >
            {{
              connection.details.paid_bills_synced
                ? T.noBillingHistory
                : T.noBills
            }}
          </p>
        </div>
        <div
          v-if="connection.details.voip_accounts"
          class="grid gap-3 sm:grid-cols-3"
        >
          <div>
            <h4 class="font-semibold">{{ T.voip }}</h4>
            <ul v-if="connection.details.voip_accounts.length">
              <li
                v-for="(account, index) in connection.details.voip_accounts"
                :key="index"
              >
                {{ T.voipAccount(account) }}
              </li>
            </ul>
            <p
              v-else
              class="text-n-slate-11"
            >
              {{ T.empty }}
            </p>
          </div>
          <div>
            <h4 class="font-semibold">{{ T.support }}</h4>
            <ul v-if="connection.details.support_records?.length">
              <li
                v-for="(entry, index) in connection.details.support_records"
                :key="index"
              >
                {{ T.supportRecord(entry) }}
                <span
                  v-if="entry.created_on"
                  class="text-n-slate-11"
                >
                  {{ date(entry.created_on) }}
                </span>
              </li>
            </ul>
            <p
              v-else
              class="text-n-slate-11"
            >
              {{ T.empty }}
            </p>
          </div>
          <div>
            <h4 class="font-semibold">{{ T.radius }}</h4>
            <ul v-if="connection.details.radius_groups?.length">
              <li
                v-for="group in connection.details.radius_groups"
                :key="group"
              >
                {{ group }}
              </li>
            </ul>
            <p
              v-else
              class="text-n-slate-11"
            >
              {{
                connection.details.radius_groups
                  ? T.empty
                  : T.radiusNotConfigured
              }}
            </p>
          </div>
        </div>
      </template>
      <p
        v-else-if="T.links[connection.link_state]"
        class="text-n-slate-11"
      >
        {{ T.links[connection.link_state] }}
      </p>
    </article>
  </section>
</template>
