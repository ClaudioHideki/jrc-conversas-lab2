<script setup>
import { computed, ref, watch, nextTick, onBeforeUnmount } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import DeskMetrics from './DeskMetrics.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  units: { type: Array, required: true },
});
const { t } = useI18n();
const tr = (key, args = {}) => t('JRC_CONTACT_CENTER.STAFF.' + key, args);
const unit = ref(props.units.length === 1 ? props.units[0].id : '');
const rows = ref([]);
const loading = ref(false);
const saving = ref(false);
const message = ref('');
const error = ref('');
const modal = ref(null);
const draft = ref(null);
const editing = ref(false);
const skill = ref('');
const query = ref('');
const status = ref('');
const page = ref(1);
const filter = ref({ q: '', state: '' });
const field = 'flex min-w-0 flex-col gap-1.5 text-xs font-semibold';
const input =
  '!m-0 !h-10 !min-w-0 !w-full !rounded-lg !border !border-solid !border-blue-200 !bg-white !px-3 !text-sm !font-normal !text-slate-900 focus:!border-blue-600 disabled:!bg-slate-50 dark:!border-slate-600 dark:!bg-slate-800 dark:!text-white';
const button =
  'inline-flex min-h-10 items-center justify-center gap-1.5 rounded-lg border border-blue-100 bg-white px-3 text-sm font-semibold text-blue-800 shadow-sm hover:bg-blue-50 disabled:opacity-50 dark:border-slate-700 dark:bg-slate-800 dark:text-blue-100';
const primary =
  'inline-flex min-h-10 items-center justify-center gap-2 rounded-lg bg-gradient-to-b from-blue-500 to-blue-700 px-4 text-sm font-semibold text-white shadow-md disabled:opacity-50';
const chip =
  'inline-flex items-center gap-1 rounded-md bg-blue-50 px-2 py-1 text-xs font-medium text-blue-800 dark:bg-blue-950 dark:text-blue-100';
const active = row => !!(row.profile?.enabled && row.eligible);
const extension = row =>
  row.profile?.sip_credential_id === row.sip?.id ? row.sip?.extension : null;
const state = row => {
  if (!row.profile) return 'UNSET';
  if (!active(row)) return 'INACTIVE';
  return row.paused_at ? 'PAUSED' : 'ACTIVE';
};
const team = row =>
  row.teams.find(x => x.id === row.profile?.team_id)?.name ||
  row.teams.map(x => x.name).join(', ');
const queues = row => row.queues.map(x => x.name).join(', ');
const canSeePauses = ref(false);
const stats = computed(() => {
  const data = rows.value;
  return [
    [
      tr('ACTIVE_COUNT'),
      data.filter(active).length,
      'i-lucide-users',
      'bg-blue-50 text-blue-700',
    ],
    [
      tr('PAUSED'),
      canSeePauses.value ? data.filter(x => x.paused_at).length : null,
      'i-lucide-circle-pause',
      'bg-amber-50 text-amber-600',
    ],
    [
      tr('NO_EXTENSION'),
      data.filter(x => !extension(x)).length,
      'i-lucide-phone-off',
      'bg-rose-50 text-rose-600',
    ],
    [
      tr('SUPERVISORS'),
      data.filter(x => x.queues.some(y => y.supervisor)).length,
      'i-lucide-shield-check',
      'bg-indigo-50 text-indigo-700',
    ],
  ];
});
const normalize = x => x.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();
const filtered = computed(() =>
  rows.value.filter(
    row =>
      (!filter.value.state || state(row) === filter.value.state) &&
      normalize(
        [
          row.name,
          row.user_id,
          extension(row),
          row.sip?.extension,
          team(row),
          queues(row),
          ...(row.profile?.skills || []),
        ].join(' ')
      ).includes(filter.value.q)
  )
);
const visible = computed(() =>
  filtered.value.slice((page.value - 1) * 10, page.value * 10)
);
const selected = computed(() =>
  rows.value.find(x => x.member_id === draft.value?.account_user_id)
);
const mainTeam = computed(() =>
  selected.value?.teams.find(x => x.id === draft.value.team_id)
);
const available = computed(() => rows.value.filter(x => !x.profile));
const suggestions = computed(() =>
  [...new Set(rows.value.flatMap(x => x.profile?.skills || []))].sort()
);
function link(section, row) {
  const params = { accountId: props.accountId, section };
  const target = { name: 'jrc_contact_center_admin_section', params };
  if (section === 'queues')
    target.query = { queues_tab: 'memberships', memberships_q: row.name };
  if (section === 'permissions')
    target.query = { permission_scope: 'users', access_users_q: row.name };
  return target;
}
const initials = name =>
  name
    .split(/\s+/)
    .map(x => x[0])
    .slice(0, 2)
    .join('')
    .toUpperCase();
function apply() {
  page.value = 1;
  filter.value = { q: normalize(query.value.trim()), state: status.value };
}
function clear() {
  query.value = '';
  status.value = '';
  apply();
}
let version = 0;
async function load() {
  version += 1;
  const id = version;
  modal.value?.close();
  draft.value = null;
  rows.value = [];
  message.value = '';
  loading.value = false;
  clear();
  if (!unit.value) return;
  loading.value = true;
  try {
    const { data } = await API.agentProfiles(props.accountId, unit.value);
    if (id !== version) return;
    if (
      String(data.account_id) !== String(props.accountId) ||
      data.unit_id !== unit.value ||
      !Array.isArray(data.items)
    )
      throw Error();
    canSeePauses.value = data.can_see_pauses === true;
    rows.value = data.items;
  } catch {
    if (id === version) message.value = 'LOAD_ERROR';
  } finally {
    if (id === version) loading.value = false;
  }
}
watch([() => props.accountId, unit], load, { immediate: true });
onBeforeUnmount(() => {
  version += 1;
});
function select(row) {
  const profile = row?.profile;
  draft.value = {
    account_user_id: row?.member_id || '',
    team_id: profile ? profile.team_id : null,
    sip_credential_id: profile
      ? profile.sip_credential_id
      : (row?.sip?.id ?? null),
    enabled: !!profile?.enabled,
    participation: profile?.participation || 'fixed',
    skills: [...(profile?.skills || [])],
    notes: profile?.notes || '',
    receive_calls: !!profile?.receive_calls,
    accept_transfers: !!profile?.accept_transfers,
    voice_capacity: profile?.voice_capacity ?? 1,
    chat_capacity: profile?.chat_capacity ?? 1,
  };
  skill.value = '';
  error.value = '';
}
async function open(row) {
  editing.value = !!row?.profile;
  select(row);
  await nextTick();
  modal.value?.showModal();
}
function close() {
  if (saving.value) return;
  modal.value?.close();
  draft.value = null;
}
function addSkill() {
  const value = skill.value.trim();
  if (!value) return;
  if (
    draft.value.skills.length >= 20 ||
    draft.value.skills.some(x => normalize(x) === normalize(value))
  ) {
    error.value = 'SKILL_ERROR';
    return;
  }
  draft.value.skills.push(value);
  skill.value = '';
  error.value = '';
}
async function save() {
  if (!selected.value || saving.value) return;
  if (skill.value.trim()) {
    addSkill();
    if (skill.value.trim()) return;
  }
  const id = version;
  const profile = selected.value.profile;
  saving.value = true;
  error.value = '';
  try {
    const { data } = await API.saveAgentProfile(
      props.accountId,
      unit.value,
      draft.value,
      profile?.id,
      profile?.revision
    );
    if (version !== id) return;
    if (
      String(data.account_id) !== String(props.accountId) ||
      String(data.unit_id) !== String(unit.value) ||
      !data.id
    )
      throw Error();
    saving.value = false;
    close();
    await load();
    if (!message.value) message.value = 'SAVED';
  } catch (e) {
    if (id === version)
      error.value = e.response?.status === 409 ? 'STALE' : 'SAVE_ERROR';
  } finally {
    saving.value = false;
  }
}
</script>

<template>
  <section
    class="min-w-0 space-y-4 text-sm text-[#091d4c] dark:text-blue-50"
    data-agent-desk
  >
    <div class="flex flex-wrap items-center gap-3">
      <label class="flex min-w-0 items-center gap-2 font-semibold"
        ><span class="shrink-0">{{ tr('UNIT') }}</span>
        <select
          v-model="unit"
          :disabled="saving"
          :class="input"
          data-agent-unit
        >
          <option value="" disabled>{{ tr('CHOOSE') }}</option>
          <option v-for="item in units" :key="item.id" :value="item.id">
            {{ item.name }}
          </option>
        </select></label
      >
      <span v-if="unit && !loading" class="ml-auto text-xs">{{
        tr('TOTAL', {
          total: rows.length,
          off: rows.filter(x => x.profile && !active(x)).length,
        })
      }}</span>
    </div>
    <p v-if="!unit" role="status">
      {{ tr(units.length ? 'UNIT_REQUIRED' : 'NO_UNITS') }}
    </p>
    <p
      v-if="message"
      role="status"
      class="rounded-lg bg-blue-50 p-3 text-blue-900"
    >
      {{ tr(message) }}
    </p>
    <p v-if="loading" role="status">{{ tr('LOADING') }}</p>
    <template v-else-if="unit && message !== 'LOAD_ERROR'">
      <DeskMetrics :items="stats" />
      <div
        class="space-y-4 rounded-2xl border border-blue-100 bg-white p-4 shadow-md dark:border-slate-700 dark:bg-slate-900"
      >
        <h2 class="m-0 text-lg font-bold">{{ tr('MANAGE') }}</h2>
        <form
          class="grid items-end gap-2 md:grid-cols-2 xl:grid-cols-[auto_minmax(180px,1fr)_170px_auto_auto]"
          @submit.prevent="apply"
        >
          <button
            type="button"
            data-agent-new
            :class="primary"
            :disabled="!available.length"
            @click="open(null)"
          >
            <span class="i-lucide-plus size-4" />{{ tr('NEW') }}
          </button>
          <input
            v-model="query"
            type="search"
            :class="input"
            :placeholder="tr('SEARCH')"
            :aria-label="tr('SEARCH')"
          />
          <label :class="field"
            >{{ tr('STATUS')
            }}<select v-model="status" :class="input">
              <option value="">{{ tr('ALL') }}</option>
              <option
                v-for="key in ['ACTIVE', 'PAUSED', 'INACTIVE', 'UNSET']"
                :key="key"
                :value="key"
              >
                {{ tr(key) }}
              </option>
            </select></label
          >
          <button :class="button" type="submit">
            <span class="i-lucide-filter size-4" />{{ tr('APPLY') }}
          </button>
          <button type="button" :class="button" @click="clear">
            <span class="i-lucide-x size-4" />{{ tr('CLEAR') }}
          </button>
        </form>
        <div class="max-w-full overflow-x-auto rounded-lg">
          <table class="w-full min-w-[960px] text-left text-xs">
            <thead
              class="bg-blue-50 text-blue-950 dark:bg-blue-950 dark:text-blue-100"
            >
              <tr>
                <th
                  v-for="key in [
                    'AGENT',
                    'USER',
                    'EXT',
                    'TEAM',
                    'QUEUES',
                    'STATUS',
                    'PAUSE',
                    'SKILLS',
                    'ACTIONS',
                  ]"
                  :key="key"
                  class="px-2 py-3"
                >
                  {{ tr(key) }}
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in visible"
                :key="row.member_id"
                data-agent-row
                class="border-b border-blue-100 hover:bg-blue-50/60 dark:border-slate-700 dark:hover:bg-slate-800"
              >
                <td class="p-2 font-semibold">
                  <div class="flex items-center gap-2">
                    <span
                      class="inline-flex size-8 shrink-0 items-center justify-center rounded-full bg-blue-100 text-blue-900"
                      >{{ initials(row.name) }}</span
                    >{{ row.name }}
                  </div>
                </td>
                <td class="p-2">#{{ row.user_id }}</td>
                <td class="p-2">{{ extension(row) || '—' }}</td>
                <td class="p-2">{{ team(row) || '—' }}</td>
                <td class="p-2">{{ queues(row) || '—' }}</td>
                <td class="p-2">
                  <span
                    class="inline-flex items-center gap-1 whitespace-nowrap rounded-full px-2 py-1 font-medium"
                    :class="
                      {
                        ACTIVE: 'bg-green-50 text-green-800',
                        PAUSED: 'bg-amber-50 text-amber-800',
                        INACTIVE: 'bg-slate-100 text-slate-700',
                        UNSET: 'bg-sky-50 text-sky-800',
                      }[state(row)]
                    "
                    ><span class="size-1.5 rounded-full bg-current" />{{
                      tr(state(row))
                    }}</span
                  >
                </td>
                <td class="p-2">
                  {{
                    row.paused_at
                      ? new Date(row.paused_at).toLocaleTimeString('pt-BR')
                      : '—'
                  }}
                </td>
                <td class="p-2">
                  <div class="flex max-w-44 flex-wrap gap-1">
                    <span
                      v-for="item in row.profile?.skills"
                      :key="item"
                      :class="chip"
                      >{{ item }}</span
                    >
                  </div>
                </td>
                <td class="p-2">
                  <div
                    class="flex flex-wrap gap-3 font-semibold text-blue-700 dark:text-blue-300"
                  >
                    <button
                      type="button"
                      class="inline-flex items-center gap-1"
                      data-agent-edit
                      @click="open(row)"
                    >
                      <span class="i-lucide-pencil size-3.5" />{{
                        tr(row.profile ? 'EDIT' : 'SETUP')
                      }}
                    </button>
                    <RouterLink
                      v-for="key in ['queues', 'permissions']"
                      :key="key"
                      :to="link(key, row)"
                      class="inline-flex items-center gap-1"
                      ><span
                        class="size-3.5"
                        :class="
                          key === 'queues'
                            ? 'i-lucide-users'
                            : 'i-lucide-shield-check'
                        "
                      />{{ tr(key) }}</RouterLink
                    >
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
        <p v-if="!filtered.length">{{ tr('NONE') }}</p>
        <footer v-else class="flex items-center gap-2 text-xs">
          {{ tr('COUNT', { count: filtered.length }) }}
          <button
            type="button"
            :aria-label="tr('PREV')"
            :disabled="page === 1"
            class="ml-auto p-2 disabled:opacity-40"
            @click="page--"
          >
            <span class="i-lucide-chevron-left size-4" />
          </button>
          <span class="rounded-lg bg-blue-700 px-3 py-2 text-white">{{
            page
          }}</span>
          <button
            type="button"
            :aria-label="tr('NEXT')"
            :disabled="page * 10 >= filtered.length"
            class="p-2 disabled:opacity-40"
            @click="page++"
          >
            <span class="i-lucide-chevron-right size-4" />
          </button>
        </footer>
      </div>
    </template>
    <dialog
      v-if="draft"
      ref="modal"
      aria-labelledby="agent-title"
      class="fixed inset-0 m-auto max-h-[94dvh] w-[94vw] max-w-3xl overflow-y-auto rounded-2xl border border-blue-100 bg-white p-0 text-sm text-[#0b2050] shadow-2xl backdrop:bg-[#071747]/40 backdrop:backdrop-blur-sm dark:border-slate-700 dark:bg-slate-900 dark:text-white"
      @cancel.prevent="close"
    >
      <header
        class="flex items-center gap-3 border-b border-blue-100 bg-gradient-to-r from-white to-blue-100 p-4 dark:from-slate-900 dark:to-blue-950"
      >
        <span
          class="inline-flex size-10 items-center justify-center rounded-xl bg-gradient-to-b from-blue-500 to-blue-800 text-white shadow-md"
          ><span class="i-lucide-user-round size-6"
        /></span>
        <div>
          <h2 id="agent-title" class="m-0 text-xl font-bold">
            {{ tr(editing ? 'EDIT_TITLE' : 'NEW') }}
          </h2>
          <div class="text-xs">{{ units.find(x => x.id === unit)?.name }}</div>
        </div>
        <button
          type="button"
          :aria-label="tr('CLOSE')"
          class="ml-auto p-2"
          :disabled="saving"
          @click="close"
        >
          <span class="i-lucide-x size-5" />
        </button>
      </header>
      <form @submit.prevent="save">
        <fieldset
          class="m-0 grid min-w-0 gap-3 border-0 p-5 sm:grid-cols-6"
          :disabled="saving"
        >
          <label class="sm:col-span-3" :class="field">
            {{ tr('USER')
            }}<select
              data-agent-user
              required
              :class="input"
              :disabled="editing"
              :value="draft.account_user_id"
              @change="
                select(
                  available.find(
                    x => String(x.member_id) === $event.target.value
                  )
                )
              "
            >
              <option disabled value="">{{ tr('CHOOSE') }}</option>
              <option
                v-for="person in editing ? [selected] : available"
                :key="person.member_id"
                :value="person.member_id"
              >
                {{ person.name }} · #{{ person.user_id }}
              </option>
            </select></label
          >
          <label class="sm:col-span-3" :class="field">
            {{ tr('NAME') }}
            <input readonly :class="input" :value="selected?.name" />
          </label>
          <template v-if="selected">
            <label class="sm:col-span-2" :class="field">
              {{ tr('SIP')
              }}<select :class="input" v-model="draft.sip_credential_id">
                <option :value="null">{{ tr('UNLINKED') }}</option>
                <option v-if="selected.sip" :value="selected.sip.id">
                  {{ selected.sip.extension }}
                </option>
              </select></label
            >
            <label class="sm:col-span-2" :class="field">
              {{ tr('PRIMARY')
              }}<select :class="input" v-model="draft.team_id">
                <option :value="null">{{ tr('UNLINKED') }}</option>
                <option
                  v-for="item in selected.teams"
                  :key="item.id"
                  :value="item.id"
                >
                  {{ item.name }}
                </option>
              </select></label
            >
            <label class="sm:col-span-2" :class="field">
              {{ tr('HEAD')
              }}<input
                disabled
                :class="input"
                :value="mainTeam?.supervisor || '—'"
            /></label>
            <div
              v-for="key in ['enabled', 'participation']"
              :key="key"
              class="sm:col-span-2"
              :class="field"
            >
              {{ tr(key) }}
              <div
                class="flex h-10 items-center gap-2 rounded-lg border border-blue-200 p-2"
              >
                <label
                  v-for="value in key === 'enabled'
                    ? [true, false]
                    : ['fixed', 'dynamic']"
                  :key="String(value)"
                  class="flex items-center gap-1"
                  :class="
                    draft[key] === value
                      ? 'text-blue-700 dark:text-blue-300'
                      : ''
                  "
                  ><input
                    v-model="draft[key]"
                    type="radio"
                    class="!m-0 size-4 accent-blue-700"
                    :value="value"
                    :disabled="key === 'enabled' && value && !selected.eligible"
                  />{{ tr(String(value)) }}</label
                >
              </div>
            </div>
            <RouterLink
              :class="field"
              class="sm:col-span-2"
              :to="link('distribution', selected)"
              >{{ tr('PRIORITY')
              }}<span
                class="flex h-10 items-center gap-1 truncate rounded-lg border border-blue-100 px-3 text-blue-700 dark:text-blue-300"
                ><span class="i-lucide-layers size-4" />{{
                  selected.queues.map(x => x.priority).join(' / ') ||
                  tr('distribution')
                }}</span
              ></RouterLink
            >
            <p
              v-if="!selected.eligible"
              class="rounded-lg bg-amber-50 p-2 text-xs text-amber-900 sm:col-span-6"
            >
              {{ tr('ELIGIBLE') }}
            </p>
            <div class="sm:col-span-6" :class="field">
              {{ tr('SKILLS') }}
              <div
                class="flex flex-wrap items-center gap-2 rounded-lg border border-blue-200 p-1.5"
              >
                <button
                  type="button"
                  v-for="(name, i) in draft.skills"
                  :key="name"
                  :class="chip"
                  @click="draft.skills.splice(i, 1)"
                >
                  {{ name }}<span class="i-lucide-x size-3" />
                </button>
                <input
                  v-model="skill"
                  data-skill
                  maxlength="40"
                  list="agent-skills"
                  :aria-label="tr('SKILLS')"
                  :placeholder="tr('ADD_SKILL')"
                  class="!m-0 !h-7 !w-32 flex-1 !border-0 !bg-transparent !text-sm"
                  @keydown.enter.prevent="addSkill"
                />
                <datalist id="agent-skills">
                  <option
                    v-for="item in suggestions"
                    :key="item"
                    :value="item"
                  />
                </datalist>
                <button
                  type="button"
                  :aria-label="tr('ADD_SKILL')"
                  class="rounded-md bg-blue-100 p-1 text-blue-800"
                  @click="addSkill"
                >
                  <span class="i-lucide-plus size-4" />
                </button>
              </div>
            </div>
            <RouterLink
              v-for="key in ['pauses', 'closures', 'hours']"
              :key="key"
              :to="link(key, selected)"
              class="sm:col-span-2"
              :class="field"
              >{{ tr(key)
              }}<span
                class="flex h-10 items-center gap-2 rounded-lg border border-blue-100 px-3 text-blue-700 dark:text-blue-300"
                ><span
                  class="size-4"
                  :class="
                    {
                      pauses: 'i-lucide-circle-pause',
                      closures: 'i-lucide-clock',
                      hours: 'i-lucide-calendar',
                    }[key]
                  " />{{ tr('SEE')
                }}<span class="i-lucide-arrow-up-right ml-auto size-4" /></span
            ></RouterLink>
            <div class="grid grid-cols-2 gap-3 sm:col-span-3">
              <label
                v-for="key in ['voice_capacity', 'chat_capacity']"
                :key="key"
                :class="field"
                >{{ tr(key)
                }}<input
                  type="number"
                  required
                  min="0"
                  max="100"
                  v-model.number="draft[key]"
                  :class="input"
              /></label>
              <label class="col-span-2" :class="field">
                {{ tr('NOTES')
                }}<textarea
                  :class="input"
                  class="!h-16 !py-2"
                  v-model="draft.notes"
                  maxlength="200"
                />
              </label>
            </div>
            <div
              class="flex flex-col justify-around gap-2 text-xs sm:col-span-3 sm:border-l sm:border-blue-100 sm:pl-4"
            >
              <label
                v-for="key in ['receive_calls', 'accept_transfers']"
                :key="key"
                class="flex items-center justify-between"
                >{{ tr(key)
                }}<input
                  type="checkbox"
                  v-model="draft[key]"
                  class="peer sr-only" /><span
                  class="flex h-5 w-10 items-center rounded-full bg-slate-300 p-0.5 peer-checked:justify-end peer-checked:bg-blue-700 peer-focus-visible:ring-2"
                  ><span class="size-4 rounded-full bg-white" /></span
              ></label>
              <RouterLink
                v-for="key in ['LISTEN', 'SUPERVISION']"
                :key="key"
                :to="link('permissions', selected)"
                class="flex items-center justify-between gap-2 text-blue-800 dark:text-blue-200"
                >{{ tr(key) }}<span class="i-lucide-lock-keyhole size-4"
              /></RouterLink>
            </div>
            <p class="text-xs text-slate-600 sm:col-span-6 dark:text-slate-300">
              {{ tr('BOUNDARY') }}
            </p>
          </template>
        </fieldset>
        <p
          v-if="error"
          class="mx-4 rounded-lg bg-amber-50 p-3 text-sm text-amber-900"
          role="alert"
        >
          {{ tr(error) }}
        </p>
        <footer
          class="flex flex-wrap justify-end gap-3 border-t border-blue-100 p-4"
        >
          <button
            type="button"
            :class="button"
            :disabled="saving"
            @click="close"
          >
            {{ tr('CANCEL') }}
          </button>
          <button
            type="submit"
            :class="primary"
            data-save-agent
            :disabled="
              !selected || saving || (draft.enabled && !selected.eligible)
            "
          >
            <span class="i-lucide-check size-4" />{{ tr('SAVE') }}
          </button>
        </footer>
      </form>
    </dialog>
  </section>
</template>
