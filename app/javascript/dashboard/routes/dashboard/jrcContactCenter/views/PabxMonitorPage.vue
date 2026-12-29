<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useMapGetter } from 'dashboard/composables/store';
import { accountMembershipAccess } from 'dashboard/helper/accountMembershipAccess';
import { useI18n } from 'vue-i18n';
import JrcContactCenterAPI from 'dashboard/api/jrcContactCenter';
import CallHistoryPanel from '../../webphone/CallHistoryPanel.vue';

const labels = {
  title: 'JRC · Monitoramento de telefonia',
  updated: 'Última atualização',
  fullscreen: 'Tela cheia',
  fullscreenError: 'Tela cheia indisponível neste navegador.',
  navigation: 'Monitoramento PABX',
  configuration: 'Configuração e sincronização',
  team: 'Equipe',
  allTeams: 'Todas as equipes',
  search: 'Buscar pessoa ou ramal',
  roster: 'Equipe ao vivo',
  agent: 'Colaborador / ramal',
  state: 'Situação',
  duration: 'Tempo',
  currentCall: 'Chamada atual',
  extension: 'Ramal {extension}',
  queues: 'Filas de atendimento',
  queueUnavailable: 'Métricas e alertas de fila indisponíveis.',
  today: 'Resultado de hoje',
  seriesUnavailable: 'Série horária indisponível.',
  registration: 'Cadastro',
  noUnit: 'Sem unidade',
  unknownLink: 'Vínculo não confirmado',
  tv: 'Modo TV',
  leaveTV: 'Sair do modo TV',
  ongoing: 'Em andamento',
  noExtensions: 'Nenhum ramal encontrado.',
  unavailable: 'Dados indisponíveis.',
  noQueues: 'Nenhuma fila encontrada.',
  noQueueData: 'Cadastro de filas indisponível.',
};
const { t } = useI18n({
  useScope: 'local',
  messages: { 'pt-BR': labels, en: labels },
});
const route = useRoute();
const user = useMapGetter('getCurrentUser');
const accountId = computed(() => route.params.accountId);
const identity = computed(() =>
  JSON.stringify([
    accountId.value,
    user.value?.id,
    user.value?.type,
    accountMembershipAccess(
      user.value?.accounts?.find(
        row => String(row.id) === String(accountId.value)
      )
    ),
  ])
);
const host = ref(null);
const snapshot = ref(null);
const message = ref('');
const lastUpdate = ref(null);
const search = ref('');
const team = ref('');
const refreshSeconds = ref(10);
const filters = ref({ unit: '', department: '', queues: '', state: '' });
const flag = value => {
  if (value == null) return '—';
  return value ? 'Sim' : 'Não';
};
const live = computed(() => snapshot.value?.additional != null);
const fields = {
  unit: 'Unidade',
  department: 'Departamento',
  queues: 'Fila',
  state: 'Situação',
};
const values = (row, key) => [row[key]].flat().filter(Boolean);
const tab = ref('overview');
const tv = ref(false);
const page = ref(0);
const fullscreenError = ref(false);

const tabs = [
  ['overview', 'Visão geral'],
  ['team', 'Equipe'],
  ['queues', 'Filas'],
  ['cdr', 'Histórico CDR'],
];
const states = {
  available: 'Disponível',
  in_call: 'Em ligação',
  ringing: 'Tocando',
  disconnected: 'Desconectado',
  registered: 'Registrado',
  busy: 'Ocupado',
  dialing: 'Discando',
  hold: 'Em espera',
  unknown: 'Não confirmado',
};
const agents = computed(() => snapshot.value?.agents ?? []);
const choices = key =>
  [...new Set(agents.value.flatMap(row => values(row, key)))].sort();
const teams = computed(() =>
  [...new Set(agents.value.flatMap(agent => agent.teams))].sort()
);
const roster = computed(() =>
  agents.value.filter(
    agent =>
      (!team.value || agent.teams.includes(team.value)) &&
      Object.entries(filters.value).every(
        ([key, value]) => !value || values(agent, key).includes(value)
      )
  )
);
const rows = computed(() => {
  const query = search.value.trim().toLocaleLowerCase('pt-BR');
  return roster.value.filter(
    agent =>
      !query ||
      agent.name.toLocaleLowerCase('pt-BR').includes(query) ||
      agent.extension.includes(query) ||
      agent.technical?.includes(query)
  );
});
const visibleRows = computed(() =>
  rows.value.slice(page.value * 8, page.value * 8 + 8)
);
const count = state => {
  if (
    !snapshot.value ||
    (state === 'in_call' && !snapshot.value.active_calls_available)
  )
    return '—';
  if (rows.value.some(agent => agent.state === 'unknown')) return '—';
  return rows.value.filter(agent => agent.state === state).length;
};
const metrics = computed(() => [
  ['Em ligação', count('in_call')],
  ['Em espera · central', snapshot.value?.waiting_calls ?? '—'],
  ...(live.value
    ? [
        ['Cadastrados', rows.value.length],
        [
          'Registrados',
          rows.value.some(row => row.state === 'unknown')
            ? '—'
            : rows.value.filter(row => row.state !== 'disconnected').length,
        ],
        ['Ocupados', count('busy')],
        ['Simultâneas · central', snapshot.value.simultaneous ?? '—'],
        ['Filas · central', snapshot.value.queues.length],
        ['IDs adicionais', snapshot.value.additional ?? '—'],
        ['Vínculo SIP', rows.value.filter(row => row.links > 0).length],
      ]
    : [['Maior espera', '—']]),
  ['Disponíveis', count('available')],
  ['Tocando', count('ringing')],
  ['Desconectados', count('disconnected')],
]);
const join = (...parts) => parts.join(' · ');
const placeholder = '—';
const sipInfo = agent =>
  join(
    [t('JRC_CONTACT_CENTER.BRD_LIVE.SIP'), agent.technical || placeholder].join(
      ' '
    ),
    [agent.links, t('JRC_CONTACT_CENTER.BRD_LIVE.LINKS')].join(' '),
    agent.unit || t('noUnit')
  );
const configuration = agent =>
  join(
    [t('JRC_CONTACT_CENTER.BRD_LIVE.ENABLED'), flag(agent.enabled)].join(' '),
    [t('JRC_CONTACT_CENTER.BRD_LIVE.WEB'), flag(agent.web)].join(' '),
    [t('JRC_CONTACT_CENTER.BRD_LIVE.RECORDING'), flag(agent.recording)].join(
      ' '
    )
  );
const queueSearch = ref('');
const matchingQueues = computed(() => {
  const queues = snapshot.value?.queues || [];
  const query = queueSearch.value.trim().toLocaleLowerCase('pt-BR');
  if (!query || tab.value !== 'queues') return queues;
  const matches = field =>
    String(field ?? '')
      .toLocaleLowerCase('pt-BR')
      .includes(query);
  return queues.filter(
    queue =>
      [queue.name, queue.number, queue.id].some(matches) ||
      queue.members?.some(
        member => matches(member.name) || matches(member.extension)
      )
  );
});
const queueSummary = queue =>
  join(
    [t('JRC_CONTACT_CENTER.BRD_LIVE.QUEUE'), queue.name].join(' '),
    [t('JRC_CONTACT_CENTER.BRD_LIVE.NUMBER'), queue.number || placeholder].join(
      ' '
    ),
    [t('JRC_CONTACT_CENTER.BRD_LIVE.ID'), queue.id].join(' '),
    [
      queue.members.length,
      queue.members.length === 1
        ? t('JRC_CONTACT_CENTER.BRD_LIVE.MEMBER')
        : t('JRC_CONTACT_CENTER.BRD_LIVE.MEMBERS'),
    ].join(' ')
  );
const memberInfo = member =>
  join(
    [
      t('JRC_CONTACT_CENTER.BRD_LIVE.PRIORITY'),
      member.penalty ?? placeholder,
    ].join(' '),
    [t('JRC_CONTACT_CENTER.BRD_LIVE.PAUSE'), flag(member.paused)].join(' ')
  );
const diagnostics = computed(() =>
  [
    [
      t('JRC_CONTACT_CENTER.BRD_LIVE.REMOTE_AGENTS'),
      snapshot.value?.distinct_agents,
    ],
    [
      t('JRC_CONTACT_CENTER.BRD_LIVE.REMOTE_MEMBERS'),
      snapshot.value?.participants_count,
    ],
    [t('JRC_CONTACT_CENTER.BRD_LIVE.CHANNELS'), snapshot.value?.channels],
    [t('JRC_CONTACT_CENTER.BRD_LIVE.ESTABLISHED'), snapshot.value?.established],
    [t('JRC_CONTACT_CENTER.BRD_LIVE.CALLS'), snapshot.value?.calls_count],
    [t('JRC_CONTACT_CENTER.BRD_LIVE.LEGS'), snapshot.value?.legs_count],
  ].filter(([, value]) => Number.isInteger(value))
);
const updated = computed(() =>
  lastUpdate.value
    ? new Date(lastUpdate.value).toLocaleTimeString('pt-BR')
    : '—'
);

watch([search, team, tv, () => JSON.stringify(filters.value)], () => {
  page.value = 0;
});
const rotation = setInterval(() => {
  if (tv.value)
    page.value =
      (page.value + 1) % Math.max(1, Math.ceil(rows.value.length / 8));
}, 10000);
onBeforeUnmount(() => clearInterval(rotation));

watch(
  [identity, refreshSeconds],
  (_, __, onCleanup) => {
    const account = accountId.value;
    let next;
    let expiry;
    let cancelled = false;
    const request = new AbortController();
    snapshot.value = null;
    lastUpdate.value = null;
    team.value = '';
    filters.value = { unit: '', department: '', queues: '', state: '' };
    search.value = '';
    queueSearch.value = '';
    message.value = 'Consultando o PABX…';

    async function refresh() {
      let retry = true;
      try {
        const { data } = await JrcContactCenterAPI.pabxMonitor(
          account,
          request.signal
        );
        if (cancelled) return;
        if (String(data.account_id) !== String(account))
          throw new Error('Unexpected account');
        if (data.status === 'not_configured') {
          snapshot.value = null;
          message.value = 'Integração PABX indisponível para esta conta.';
          return;
        }
        const observation = Date.parse(data.observed_at);
        if (data.status !== 'ok' || !Number.isFinite(observation))
          throw new Error('Invalid snapshot');

        clearTimeout(expiry);
        snapshot.value = data;
        lastUpdate.value = data.observed_at;
        message.value = '';
        if (page.value * 8 >= rows.value.length) page.value = 0;
        expiry = setTimeout(
          () => {
            snapshot.value = null;
            message.value = 'Dados desatualizados. Aguardando nova coleta.';
          },
          Math.max(30000, refreshSeconds.value * 2000)
        );
      } catch (error) {
        if (cancelled) return;
        clearTimeout(expiry);
        snapshot.value = null;
        retry = ![401, 403].includes(error.response?.status);
        message.value = retry
          ? 'Falha de comunicação com o PABX.'
          : 'Acesso ao monitoramento indisponível.';
      } finally {
        if (!cancelled && retry)
          next = setTimeout(refresh, refreshSeconds.value * 1000);
      }
    }

    if (account && user.value?.id) refresh();
    onCleanup(() => {
      cancelled = true;
      request.abort();
      clearTimeout(next);
      clearTimeout(expiry);
    });
  },
  { immediate: true, flush: 'sync' }
);

function toggleTV() {
  tab.value = 'overview';
  tv.value = !tv.value;
}

async function fullscreen() {
  try {
    if (document.fullscreenElement === host.value)
      await document.exitFullscreen();
    else await host.value.requestFullscreen();
    fullscreenError.value = false;
  } catch {
    fullscreenError.value = true;
  }
}
</script>

<template>
  <section
    ref="host"
    :class="{ 'fixed inset-0 z-50': tv }"
    class="flex h-full min-h-0 flex-col gap-3 overflow-auto bg-n-background p-3 text-n-slate-12"
  >
    <header
      class="flex flex-wrap items-center justify-between gap-3 rounded-xl bg-blue-950 px-4 py-3 text-white"
    >
      <h1 class="text-lg font-semibold !text-white">{{ t('title') }}</h1>
      <div class="flex flex-wrap items-center gap-3 text-sm">
        <label class="flex items-center gap-2 !text-white">
          <span>{{ t('JRC_CONTACT_CENTER.BRD_LIVE.REFRESH') }}</span>
          <select
            v-model.number="refreshSeconds"
            class="!m-0 !w-auto !bg-white !text-slate-900"
          >
            <option
              v-for="seconds in [10, 15, 30, 60]"
              :key="seconds"
              :value="seconds"
            >
              {{ seconds }} {{ t('JRC_CONTACT_CENTER.BRD_LIVE.SECONDS') }}
            </option>
          </select>
        </label>
        <span>{{ t('updated') }} {{ updated }}</span>
        <RouterLink
          :to="{
            name: 'jrc_contact_center_pabx_configuration',
            params: { accountId },
          }"
          class="rounded border border-white/50 px-3 py-1"
          data-pabx-configuration-link
        >
          {{ t('configuration') }}
        </RouterLink>
        <button
          type="button"
          class="rounded border border-white/50 px-3 py-1"
          :aria-pressed="tv"
          @click="toggleTV"
        >
          {{ tv ? t('leaveTV') : t('tv') }}
        </button>
        <button
          type="button"
          class="rounded border border-white/50 px-3 py-1"
          @click="fullscreen"
        >
          {{ t('fullscreen') }}
        </button>
      </div>
    </header>
    <p v-if="fullscreenError" role="status" class="text-sm">
      {{ t('fullscreenError') }}
    </p>
    <div
      v-if="live && !tv && (diagnostics.length || snapshot.generated_at)"
      class="flex flex-wrap gap-3 text-xs text-n-slate-11"
    >
      <span
        v-for="[key, value] in diagnostics"
        :key="key"
        class="inline-flex items-center"
      >
        {{ join(key, value) }}
      </span>
      <span v-if="snapshot.generated_at">
        {{
          join(
            t('JRC_CONTACT_CENTER.BRD_LIVE.GENERATED'),
            new Date(snapshot.generated_at).toLocaleString('pt-BR')
          )
        }}
      </span>
    </div>
    <nav
      v-if="!tv"
      :aria-label="t('navigation')"
      class="flex flex-wrap gap-2 border-b border-n-weak"
    >
      <button
        v-for="[key, label] in tabs"
        :key="key"
        type="button"
        :aria-pressed="tab === key"
        class="rounded-t px-3 py-2 text-sm"
        :class="{ 'bg-n-brand/10 font-semibold text-n-brand': tab === key }"
        @click="tab = key"
      >
        {{ label }}
      </button>
    </nav>
    <p
      v-if="message"
      role="status"
      class="rounded-lg border border-n-weak bg-n-solid-2 p-3 text-sm"
    >
      {{ message }}
    </p>
    <div
      v-if="tab === 'overview' || tab === 'team'"
      class="flex flex-wrap gap-2"
    >
      <span class="rounded-lg border border-n-weak px-3 py-2 text-sm">{{
        snapshot?.account_name || 'Conta atual'
      }}</span>
      <select
        v-model="team"
        :aria-label="t('team')"
        class="m-0 w-auto min-w-40"
      >
        <option value="">{{ t('allTeams') }}</option>
        <option v-for="name in teams" :key="name">{{ name }}</option>
      </select>
      <template v-if="live">
        <select
          v-for="(title, key) in fields"
          :key="key"
          v-model="filters[key]"
          :aria-label="title"
          class="m-0 w-auto max-w-full"
        >
          <option value="">
            {{ join(title, t('JRC_CONTACT_CENTER.BRD_LIVE.ALL')) }}
          </option>
          <option v-for="value in choices(key)" :key="value" :value="value">
            {{ key === 'state' ? states[value] : value }}
          </option>
        </select>
      </template>
      <input
        v-model="search"
        type="search"
        :aria-label="t('search')"
        :placeholder="t('search')"
        class="m-0 min-w-44 flex-1"
      />
    </div>
    <dl
      v-if="tab === 'overview'"
      class="grid grid-cols-[repeat(auto-fit,minmax(136px,1fr))] gap-2"
    >
      <div
        v-for="[label, value] in metrics"
        :key="label"
        class="rounded-xl border border-n-weak bg-n-solid-1 px-4 py-3"
      >
        <dt class="text-sm">{{ label }}</dt>
        <dd class="text-2xl font-semibold tabular-nums">{{ value }}</dd>
      </div>
    </dl>
    <div
      class="grid gap-3"
      :class="{
        'xl:grid-cols-[minmax(0,2.3fr)_minmax(0,1fr)]': tab === 'overview',
      }"
    >
      <section
        v-if="tab === 'overview' || tab === 'team'"
        class="min-w-0 overflow-hidden rounded-xl border border-n-weak bg-n-solid-1"
      >
        <h2 class="px-4 py-3 text-lg font-semibold">{{ t('roster') }}</h2>
        <div class="overflow-x-auto">
          <table class="w-full text-left text-sm">
            <thead class="bg-n-brand/10">
              <tr>
                <th class="p-3">{{ t('agent') }}</th>
                <th class="p-3">{{ t('team') }}</th>
                <th class="p-3">{{ t('state') }}</th>
                <th class="p-3">
                  {{ live ? t('registration') : t('duration') }}
                </th>
                <th class="p-3">{{ t('currentCall') }}</th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="agent in visibleRows"
                :key="agent.id ?? agent.extension"
                class="border-t border-n-weak"
              >
                <td class="px-3 py-2">
                  <div class="font-bold">{{ agent.name }}</div>
                  <div class="text-n-slate-11">
                    {{ t('extension', { extension: agent.extension }) }}
                  </div>
                  <template v-if="live">
                    <div class="text-xs">{{ sipInfo(agent) }}</div>
                    <strong v-if="agent.links > 1" class="text-amber-700">{{
                      t('JRC_CONTACT_CENTER.BRD_LIVE.SHARED')
                    }}</strong>
                  </template>
                </td>
                <td class="px-3">
                  {{ agent.teams.join(', ') || '—' }}
                  <div
                    v-if="live"
                    class="mt-1 break-words text-xs font-medium text-n-slate-11"
                  >
                    {{ t('JRC_CONTACT_CENTER.BRD_LIVE.QUEUES') }}
                    {{ agent.queues.join(', ') || placeholder }}
                  </div>
                </td>
                <td class="px-3">
                  <span class="rounded-full bg-n-brand/10 px-2 py-1">{{
                    states[agent.state]
                  }}</span>
                </td>
                <td class="px-3">
                  <template v-if="live">
                    <div>{{ configuration(agent) }}</div>
                    <div
                      v-if="agent.registered != null"
                      class="mt-1 text-xs text-n-slate-11"
                    >
                      {{
                        join(
                          t('JRC_CONTACT_CENTER.BRD_LIVE.REGISTER'),
                          flag(agent.registered)
                        )
                      }}
                    </div>
                  </template>
                  <template v-else>{{ placeholder }}</template>
                </td>
                <td class="px-3">
                  {{ agent.state === 'in_call' ? t('ongoing') : placeholder }}
                </td>
              </tr>
              <tr v-if="!visibleRows.length">
                <td colspan="5" class="p-4">
                  {{ snapshot ? t('noExtensions') : t('unavailable') }}
                </td>
              </tr>
            </tbody>
          </table>
          <div
            v-if="!tv && rows.length > 8"
            class="flex justify-end items-center gap-4 p-3"
          >
            <button :disabled="page === 0" @click="page--">
              {{ t('JRC_CONTACT_CENTER.BRD_LIVE.PREVIOUS') }}
            </button>
            {{ [page + 1, Math.ceil(rows.length / 8)].join(' / ') }}
            <button :disabled="(page + 1) * 8 >= rows.length" @click="page++">
              {{ t('JRC_CONTACT_CENTER.BRD_LIVE.NEXT') }}
            </button>
          </div>
        </div>
      </section>
      <section
        v-if="tab === 'overview' || tab === 'queues'"
        class="rounded-xl border border-n-weak bg-n-solid-1 p-4"
      >
        <h2 class="text-lg font-semibold">{{ t('queues') }}</h2>
        <input
          v-if="tab === 'queues' && live && snapshot?.queues?.length"
          v-model="queueSearch"
          type="search"
          data-queue-search
          class="mt-3 w-full rounded-lg"
          :placeholder="t('JRC_CONTACT_CENTER.BRD_LIVE.QUEUE_SEARCH')"
          :aria-label="t('JRC_CONTACT_CENTER.BRD_LIVE.QUEUE_SEARCH')"
        />
        <ul v-if="matchingQueues.length" class="mt-2 list-none space-y-2">
          <li
            v-for="queue in matchingQueues"
            :key="queue.id ?? queue.name"
            class="rounded-lg border border-n-weak px-3 py-2"
          >
            <details v-if="queue.members">
              <summary class="cursor-pointer font-medium">
                {{ queueSummary(queue) }}
              </summary>
              <p class="my-2 text-xs">
                {{
                  queue.strategy ||
                  t('JRC_CONTACT_CENTER.BRD_LIVE.STRATEGY_MISSING')
                }}
              </p>
              <div
                v-for="(member, index) in queue.members"
                :key="index"
                class="border-t border-n-weak py-2 text-sm"
              >
                {{ member.name || t('unknownLink') }}
                {{
                  join(member.extension, states[member.state] || placeholder)
                }}
                <div class="text-xs">{{ memberInfo(member) }}</div>
              </div>
            </details>
            <template v-else>{{ queue.name }}</template>
          </li>
        </ul>
        <p v-else class="mt-2 text-sm">
          {{
            snapshot?.queues?.length
              ? t('JRC_CONTACT_CENTER.BRD_LIVE.QUEUE_EMPTY')
              : snapshot?.queues
                ? t('noQueues')
                : t('noQueueData')
          }}
        </p>
        <p v-if="!live" class="mt-2 text-sm text-n-slate-11">
          {{ t('queueUnavailable') }}
        </p>
      </section>
    </div>
    <section
      v-if="tab === 'overview'"
      class="rounded-xl border border-n-weak bg-n-solid-1 p-4"
    >
      <h2 class="text-lg font-semibold">{{ t('today') }}</h2>
      <dl class="mt-2 grid grid-cols-2 gap-2 text-sm md:grid-cols-4">
        <div
          v-for="label in [
            'Recebidas',
            'Atendidas',
            'Abandonadas',
            'Espera média',
          ]"
          :key="label"
        >
          <dt>{{ label }}</dt>
          <dd>{{ placeholder }}</dd>
        </div>
      </dl>
      <p class="mt-2 text-sm text-n-slate-11">{{ t('seriesUnavailable') }}</p>
    </section>
    <section
      v-if="tab === 'cdr'"
      class="rounded-xl border border-n-weak bg-n-solid-1 p-4"
    >
      <CallHistoryPanel :key="route.params.accountId" />
    </section>
  </section>
</template>
