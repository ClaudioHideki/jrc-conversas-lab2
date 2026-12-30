<script setup>
import { deskQuery, showCatalogSync } from '../controlDeskView';
import { computed, nextTick, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import API from 'dashboard/api/jrcContactCenter';
import TeamsAPI from 'dashboard/api/teams';
import CustomRoleAPI from 'dashboard/api/customRole';
import { useMapGetter } from 'dashboard/composables/store';
import NativeRoleEditor from './NativeRoleEditor.vue';
import QueueDesk from './QueueDesk.vue';
import PabxRoutingDesk from './PabxRoutingDesk.vue';
import ExtensionDesk from './ExtensionDesk.vue';
import BrdSuite from './BrdSuite.vue';
import PabxLineDesk from './PabxLineDesk.vue';
import { usePabxCatalogLabel } from './usePabxCatalogLabel';
import PabxCatalog from './PabxCatalog.vue';
import PabxPublication from './PabxPublication.vue';
import NativeRolePermissions from './NativeRolePermissions.vue';
import AuthorityAssignments from './AuthorityAssignments.vue';
import ConfigurationRevisionConflict from './ConfigurationRevisionConflict.vue';
import PauseOperationalWorkspace from './PauseOperationalWorkspace.vue';
import AcwRulesEditor from './AcwRulesEditor.vue';
import AcwFormLibrary from './AcwFormLibrary.vue';
import EndingReasonCatalog from './EndingReasonCatalog.vue';
import EndingScopedRuleEditor from './EndingScopedRuleEditor.vue';
import AudioFolderLibrary from './AudioFolderLibrary.vue';
import CalendarLibrary from './CalendarLibrary.vue';
import RecordingPolicyDraftEditor from './RecordingPolicyDraftEditor.vue';
import QueueWithdrawalConfirmation from './QueueWithdrawalConfirmation.vue';
import TeamRosterWithdrawalConfirmation from './TeamRosterWithdrawalConfirmation.vue';
import TeamSupervisionEditor from './TeamSupervisionEditor.vue';
import TeamQueueSummary from './TeamQueueSummary.vue';
import TeamQueueLinksEditor from './TeamQueueLinksEditor.vue';
import TeamQueueLinksPanel from './TeamQueueLinksPanel.vue';
import TeamQueuePolicies from './TeamQueuePolicies.vue';
import { useQueueWithdrawalReview } from '../composables/useQueueWithdrawalReview';
import {
  teamRosterReviewAuthority,
  useTeamRosterWithdrawalReview,
} from '../composables/useTeamRosterWithdrawalReview';
import { useConfigurationRevision } from '../composables/useConfigurationRevision';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  card: { type: Object, required: true },
  context: { type: Object, required: true },
});
const emit = defineEmits(['changed']);
const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const currentUser = useMapGetter('getCurrentUser');
const key = computed(() => props.card.key);
const directory = computed(() => props.context.native_links?.access_reader);
const canBrowseAccess = computed(
  () => props.context.native_links?.access_editor || directory.value
);
const scopes = computed(() =>
  directory.value === 'self' ? ['users'] : ['profiles', 'teams', 'users']
);
const deskRead = computed(() => props.card.desk_read === true);
const routingEditor = computed(
  () =>
    ['numbers', 'ivr'].includes(key.value) &&
    showCatalogSync(props.context, key.value)
);
const showQueues = ref(false);
const deskList = computed(
  () => deskRead.value && !['permissions', 'approvals'].includes(key.value)
);
const permissionScope = computed({
  get: () => {
    const selected = route.query.permission_scope;
    if (directory.value === 'self') return 'users';
    if (['users', 'teams'].includes(selected) && canBrowseAccess.value)
      return selected;
    return canBrowseAccess.value && !props.context.native_links?.role_editor
      ? 'users'
      : 'profiles';
  },
  set: value =>
    router.replace({ query: { ...route.query, permission_scope: value } }),
});
const tab = computed({
  get: () =>
    ['queues', 'teams', 'memberships'].includes(route.query.queues_tab)
      ? route.query.queues_tab
      : 'queues',
  set: value =>
    router.replace({ query: { ...route.query, queues_tab: value } }),
});
const queueDesk = computed(() => key.value === 'queues' && !deskRead.value);
const queueList = computed(() => queueDesk.value && tab.value === 'queues');
const queueFilter = computed(() => {
  if (!queueDesk.value || tab.value !== 'memberships') return null;
  return props.context.queues?.find(
    item => String(item.id) === route.query.memberships_queue
  );
});
function seeParticipants(row) {
  router.replace({
    query: {
      ...route.query,
      queues_tab: 'memberships',
      memberships_queue: String(row.id),
      memberships_q: undefined,
      memberships_status: undefined,
      memberships_page: 1,
    },
  });
}
const q = ref('');
const status = ref('');
const items = ref([]);
const agents = ref([]);
const meta = ref({ page: 1, pages: 0, total: 0 });
const failed = ref(false);
const loading = ref(false);
const teamManage = ref(false);
const dialog = ref(null);
const draft = ref({});
const editing = ref(null);
const brdQueueId = ref('');
const canMapBrdQueue = computed(() => {
  const original = editing.value?.external_ref;
  return !original || /^brd:queue:[1-9]\d{0,14}$/.test(original);
});
const saving = ref(false);
const opening = ref(false);
const savingMembers = ref(false);
const savingRole = ref(false);
const teamSectionBusy = ref(false);
const teamEditorTab = ref('general');
const teamVisitedTabs = ref([]);
const teamEditorTabs = computed(() => [
  { key: 'general', label: t('JRC_CONTACT_CENTER_TEAMS.TABS.general') },
  { key: 'members', label: t('JRC_CONTACT_CENTER_TEAMS.TABS.members') },
  ...(props.context.native_links?.access_editor
    ? [
        { key: 'queues', label: t('JRC_CONTACT_CENTER_TEAMS.TABS.queues') },
        {
          key: 'supervision',
          label: t('JRC_CONTACT_CENTER_TEAMS.TABS.supervision'),
        },
        { key: 'hours', label: t('JRC_CONTACT_CENTER_TEAMS.TABS.hours') },
        {
          key: 'distribution',
          label: t('JRC_CONTACT_CENTER_TEAMS.TABS.distribution'),
        },
      ]
    : []),
]);
const selectTeamTab = value => {
  if (saving.value || savingMembers.value || teamSectionBusy.value) return;
  teamEditorTab.value = value;
  if (!teamVisitedTabs.value.includes(value)) teamVisitedTabs.value.push(value);
};
const moveTeamTab = (event, index) => {
  const count = teamEditorTabs.value.length;
  const next = {
    ArrowRight: (index + 1) % count,
    ArrowLeft: (index + count - 1) % count,
    Home: 0,
    End: count - 1,
  }[event.key];
  if (next === undefined) return;
  event.preventDefault();
  selectTeamTab(teamEditorTabs.value[next].key);
  event.currentTarget.parentElement
    .querySelectorAll('[role="tab"]')
    [next]?.focus();
};
const teamMemberIds = ref([]);
const savedTeamMemberIds = ref([]);
const membersSaved = ref(false);
const invalidAttributes = ref([]);
const selectedRoleId = ref('');
const formError = ref('');
let generation = 0;
const resource = computed(() => {
  if (deskList.value) return key.value;
  if (key.value === 'queues') return tab.value;
  return { general: 'units', closures: 'acw_policy' }[key.value] || key.value;
});
const syncCard = computed(
  () =>
    (['extensions', 'audio', 'hours'].includes(key.value) ||
      (key.value === 'queues' && resource.value === 'queues')) &&
    showCatalogSync(props.context, key.value)
);
const catalogLabel = usePabxCatalogLabel();
const localView = ref(false);
const lines = ref(null);
const registering = ref(false);
const lineDesk = computed(
  () => syncCard.value && ['queues', 'extensions'].includes(key.value)
);
const remoteLines = computed(() => lineDesk.value && !localView.value);
const canPublish = computed(
  () =>
    !!(
      props.context.capabilities?.configuration_global &&
      props.context.capabilities?.administer &&
      props.context.capabilities?.publish
    )
);
const administrationAuthority = computed(() =>
  JSON.stringify({
    actor: teamRosterReviewAuthority(currentUser.value, props.accountId),
    capabilities: props.context.capabilities,
    nativeLinks: props.context.native_links,
  })
);
const configurationRevision = useConfigurationRevision({
  accountId: computed(() => props.accountId),
  resource,
  draft,
});
const withdrawal = useQueueWithdrawalReview({
  accountId: computed(() => props.accountId),
  resource,
  record: editing,
  draft,
  allowed: computed(() => props.context.capabilities.configure),
});
const teamWithdrawal = useTeamRosterWithdrawalReview({
  accountId: computed(() => props.accountId),
  teamId: computed(() => editing.value?.id),
  agentsList: teamMemberIds,
  authority: computed(() => ({
    ...teamRosterReviewAuthority(currentUser.value, props.accountId),
    capabilities: props.context.capabilities,
  })),
});
const configurationSaveAllowed = () => {
  const expectsRecord = Boolean(
    editing.value?.id &&
      ['units', 'queues', 'memberships'].includes(resource.value)
  );
  const expectsPolicy = key.value === 'closures';
  return (
    (!expectsPolicy ||
      (configurationRevision.state.required &&
        String(configurationRevision.state.id) === String(props.accountId))) &&
    configurationRevision.canSave.value &&
    withdrawal.canSave.value &&
    (!expectsRecord ||
      (configurationRevision.state.required &&
        String(configurationRevision.state.id) === String(editing.value.id)))
  );
};
const pending = computed(() => props.card.state === 'pending_contract');
const local = computed(() =>
  ['units', 'queues', 'memberships', 'teams'].includes(resource.value)
);
const canEdit = computed(
  () =>
    !deskRead.value &&
    props.context.capabilities.configure &&
    local.value &&
    (resource.value !== 'teams' || teamManage.value)
);
const canConfigureAcw = computed(
  () =>
    key.value === 'closures' &&
    props.context.capabilities.configuration_global === true
);
const canConfigureScopedRules = computed(
  () =>
    key.value === 'closures' &&
    props.context.capabilities.configure === true &&
    !canConfigureAcw.value
);
const formsOpen = ref(false);
const reasonsOpen = ref(false);
const automationOpen = ref(false);
watch(
  [key, () => props.accountId, canConfigureAcw, canConfigureScopedRules],
  () => {
    formsOpen.value = false;
    reasonsOpen.value = false;
    automationOpen.value = false;
  }
);
const roleForReview = computed(() =>
  items.value.find(row => String(row.id) === String(selectedRoleId.value))
);
const permissionLabel = permission =>
  t(`CUSTOM_ROLE.PERMISSIONS.${permission.toUpperCase()}`);
const canEditRoles = computed(
  () => key.value === 'permissions' && props.context.native_links?.role_editor
);
const label = name => t(`JRC_CONTACT_CENTER.ADMIN.${name}`);
const queueStrategyLabels = new Map([
  ['provider', t('JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.PROVIDER')],
  ['round_robin', t('JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.ROUND_ROBIN')],
]);
const queueStatusLabels = new Map([
  ['active', label('ACTIVE')],
  ['inactive', label('INACTIVE')],
]);
const invalid = name => invalidAttributes.value.includes(name) || undefined;
const title = computed(() =>
  ['audit', 'events'].includes(key.value)
    ? label(key.value.toUpperCase())
    : t(`JRC_CONTACT_CENTER.ADMIN.CARDS.${key.value}.NAME`)
);
const configurationTitle = computed(() => {
  if (key.value === 'closures')
    return t('JRC_CONTACT_CENTER.ACW_RULES.CONFIGURATION_TITLE');
  const subject =
    key.value === 'queues' ? label(`RESOURCES.${resource.value}`) : title.value;
  return `${subject} — ${label(editing.value ? 'EDIT' : 'CREATE')}`;
});
const queryValue = suffix => route.query[`${resource.value}_${suffix}`];
const page = computed(() => {
  const value = Number(queryValue('page') || 1);
  return Number.isSafeInteger(value) && value > 0 ? value : 1;
});
const tableRows = computed(() =>
  items.value.map(row => ({
    ...row,
    displayName:
      (resource.value === 'integrations'
        ? label(`CAPABILITIES.${row.name}`)
        : row.name) ||
      row.user_name ||
      row.event_type ||
      label('PABX_CONNECTION'),
    detail:
      resource.value === 'pabx'
        ? label(row.configured ? 'PABX_CONFIGURED' : 'PABX_NOT_CONFIGURED')
        : row.code ||
          row.extension ||
          row.queue_name ||
          row.description ||
          (row.state || row.status
            ? label(`STATES.${row.state || row.status}`)
            : ''),
  }))
);
const changePage = value =>
  router.replace({
    query: { ...route.query, [`${resource.value}_page`]: value },
  });
const search = () =>
  router.replace({
    query: {
      ...route.query,
      [`${resource.value}_q`]: q.value || undefined,
      [`${resource.value}_status`]: status.value || undefined,
      [`${resource.value}_page`]: 1,
    },
  });
function filterQueues(query, state) {
  q.value = query;
  status.value = state;
  search();
}
const clear = () => {
  q.value = '';
  status.value = '';
  if (queueFilter.value) {
    router.replace({
      query: {
        ...route.query,
        memberships_page: 1,
        memberships_queue: undefined,
        memberships_q: undefined,
        memberships_status: undefined,
      },
    });
    return;
  }
  search();
};
const openTeamAuthority = row =>
  router.replace({
    name: 'jrc_contact_center_admin_section',
    params: { accountId: props.accountId, section: 'permissions' },
    query: {
      permission_scope: 'teams',
      access_teams_q: row.name,
      access_teams_page: 1,
    },
  });
const load = async () => {
  generation += 1;
  const version = generation;
  opening.value = false;
  items.value = [];
  agents.value = [];
  teamManage.value = false;
  meta.value = { page: page.value, pages: 0, total: 0 };
  failed.value = false;
  if (
    !deskList.value &&
    (pending.value ||
      ['closures', 'approvals', 'pauses'].includes(key.value) ||
      (key.value === 'permissions' &&
        (!canEditRoles.value || permissionScope.value !== 'profiles')))
  )
    return;
  loading.value = true;
  const params = {
    page: page.value,
    per_page: 20,
    ...(queueFilter.value ? { queue_id: queueFilter.value.id } : {}),
    q: queryValue('q') || '',
    status: queryValue('status') || '',
  };
  try {
    let response;
    if (resource.value === 'permissions') {
      response = await CustomRoleAPI.get();
      if (version !== generation) return;
      items.value = response.data;
      selectedRoleId.value = '';
      return;
    }
    if (key.value === 'extensions') {
      response = await API.administrativeList(
        props.accountId,
        'extensions',
        {}
      );
      if (version !== generation) return;
      const scoped = response.data.account_id;
      if (
        (scoped == null &&
          (!deskRead.value || props.context.capabilities?.publish)) ||
        (scoped != null && String(scoped) !== String(props.accountId))
      ) {
        failed.value = true;
        return;
      }
    } else if (deskList.value)
      response = await API.administrativeList(
        props.accountId,
        key.value,
        params
      );
    else if (resource.value === 'units')
      response = await API.units(props.accountId, params);
    else if (resource.value === 'queues')
      response = await API.queues(props.accountId, params);
    else if (resource.value === 'memberships')
      response = await API.queueMemberships(props.accountId, params);
    else
      response = await API.administrativeList(
        props.accountId,
        resource.value,
        params
      );
    if (version !== generation) return;
    items.value = response.data.items || [];
    meta.value = response.data.meta || {
      page: 1,
      pages: 1,
      total: items.value.length,
    };
    agents.value = response.data.agents || [];
    teamManage.value = response.data.can_manage === true;
  } catch {
    if (version === generation) failed.value = true;
  } finally {
    if (version === generation) loading.value = false;
  }
};
const reprocess = async row => {
  if (saving.value) return;
  saving.value = true;
  try {
    await API.reprocessEvent(props.accountId, row.id);
    await load();
  } catch {
    failed.value = true;
  } finally {
    saving.value = false;
  }
};
const open = async row => {
  if (opening.value || saving.value || savingMembers.value) return;
  const version = generation;
  opening.value = true;
  registering.value = false;
  editing.value = row || null;
  brdQueueId.value =
    row?.external_ref?.match(/^brd:queue:([1-9]\d{0,14})$/)?.[1] || '';
  formError.value = '';
  invalidAttributes.value = [];
  membersSaved.value = false;
  teamEditorTab.value = 'general';
  teamVisitedTabs.value = [];
  teamSectionBusy.value = false;
  teamMemberIds.value = [];
  draft.value = row
    ? JSON.parse(JSON.stringify(row))
    : {
        name: '',
        code: '',
        kind: 'sac',
        timezone: 'America/Sao_Paulo',
        status: 'active',
        strategy: 'provider',
        service_kind: 'voice',
        unit_id: '',
        queue_id: queueFilter.value?.id || '',
        account_user_id: '',
        role: 'agent',
        priority: 100,
        active: true,
        settings: {},
        description: '',
        participates: true,
        supervises: false,
      };
  configurationRevision.capture(row);
  try {
    if (resource.value === 'teams' && row) {
      const response = await TeamsAPI.getAgents({ teamId: row.id });
      if (version !== generation) return;
      teamMemberIds.value = response.data.map(member => member.id);
      savedTeamMemberIds.value = [...teamMemberIds.value];
    }
    if (key.value === 'closures') {
      const response = await API.acwPolicy(props.accountId);
      if (version !== generation) return;
      const policy = response.data.item;
      configurationRevision.capture(policy);
      const format = seconds =>
        seconds % 60
          ? ''
          : `${String(Math.floor(seconds / 3600)).padStart(2, '0')}:${String((seconds / 60) % 60).padStart(2, '0')}`;
      draft.value = {
        voice: format(policy.limits.voice),
        whatsapp: format(policy.limits.whatsapp),
        voice_required: policy.voice_required,
        voice_reason_catalog: policy.voice_reason_catalog?.entries || [],
        ...(Array.isArray(policy.voice_rules)
          ? { voice_rules: policy.voice_rules.map(rule => ({ ...rule })) }
          : {}),
        ...(Array.isArray(policy.voice_form_bindings)
          ? {
              voice_form_bindings: policy.voice_form_bindings.map(
                bindingRow => ({
                  rule_id: bindingRow.rule_id,
                  form_id: bindingRow.form_id,
                  revision: bindingRow.revision,
                  required_fields: [...bindingRow.required_fields],
                })
              ),
            }
          : {}),
      };
    }
    await nextTick();
    if (version === generation) dialog.value.open();
  } catch {
    if (version === generation) failed.value = true;
  } finally {
    if (version === generation) opening.value = false;
  }
};
const saveTeamMembers = async () => {
  if (
    savingMembers.value ||
    saving.value ||
    !canEdit.value ||
    !editing.value ||
    !teamWithdrawal.canSave.value
  )
    return;
  const version = generation;
  const requestKey = teamWithdrawal.fingerprint();
  savingMembers.value = true;
  formError.value = '';
  membersSaved.value = false;
  try {
    await TeamsAPI.updateAgents({
      teamId: editing.value.id,
      agentsList: [...teamMemberIds.value],
      ...teamWithdrawal.options(),
    });
    if (version === generation && requestKey === teamWithdrawal.fingerprint()) {
      membersSaved.value = true;
      savedTeamMemberIds.value = [...teamMemberIds.value];
      teamWithdrawal.clear();
      await load();
    }
  } catch (error) {
    if (
      version === generation &&
      !teamWithdrawal.handleError(error, requestKey)
    )
      formError.value = error.response?.data?.error || label('SAVE_ERROR');
  } finally {
    savingMembers.value = false;
  }
};
const save = async () => {
  if (key.value === 'permissions') return;
  if (
    resource.value === 'teams' &&
    (teamSectionBusy.value || teamEditorTab.value !== 'general')
  )
    return;
  if (saving.value || savingMembers.value || !configurationSaveAllowed())
    return;
  if (
    resource.value === 'teams' &&
    editing.value &&
    (teamMemberIds.value.length !== savedTeamMemberIds.value.length ||
      teamMemberIds.value.some(id => !savedTeamMemberIds.value.includes(id)))
  ) {
    formError.value = label('TEAM_MEMBERS_UNSAVED');
    return;
  }
  saving.value = true;
  formError.value = '';
  invalidAttributes.value = [];
  const version = generation;
  const account = props.accountId;
  try {
    const row = draft.value;
    const id = editing.value?.id;
    let registered;
    if (key.value === 'closures') {
      const seconds = value => {
        if (!/^\d{2}:[0-5]\d$/.test(value))
          throw new Error(label('TIME_INVALID'));
        const [hours, minutes] = value.split(':').map(Number);
        const result = (hours * 60 + minutes) * 60;
        if (result < 60 || result > 3600)
          throw new Error(label('TIME_INVALID'));
        return result;
      };
      await API.updateAcwPolicy(
        account,
        { voice: seconds(row.voice), whatsapp: seconds(row.whatsapp) },
        {
          voice_required: row.voice_required,
          ...(Array.isArray(row.voice_rules)
            ? { voice_rules: row.voice_rules }
            : {}),
          ...(Array.isArray(row.voice_form_bindings)
            ? { voice_form_bindings: row.voice_form_bindings }
            : {}),
          ...configurationRevision.options(),
        }
      );
    } else if (resource.value === 'units')
      await API.saveUnit(
        account,
        {
          name: row.name,
          code: row.code,
          kind: row.kind,
          timezone: row.timezone,
          status: row.status,
          settings: row.settings || {},
        },
        id,
        configurationRevision.options()
      );
    else if (resource.value === 'queues') {
      const response = await API.saveQueue(
        account,
        {
          name: row.name,
          code: row.code,
          unit_id: row.unit_id,
          status: row.status,
          strategy: row.strategy,
          service_kind: row.service_kind,
          ...(row.service_kind === 'voice' &&
          canMapBrdQueue.value &&
          (brdQueueId.value || editing.value?.external_ref)
            ? {
                external_ref: brdQueueId.value
                  ? 'brd:queue:' + brdQueueId.value
                  : null,
              }
            : {}),
        },
        id,
        configurationRevision.options()
      );
      const item = response?.data?.item;
      if (
        registering.value &&
        !id &&
        String(response?.data?.account_id) === String(account) &&
        item?.id &&
        item.service_kind === 'voice' &&
        !item.external_ref &&
        String(item.unit_id) === String(row.unit_id)
      )
        registered = item;
    } else if (resource.value === 'memberships')
      await API.saveQueueMembership(
        account,
        {
          queue_id: row.queue_id,
          account_user_id: row.account_user_id,
          participates: row.participates,
          supervises: row.supervises,
          active: row.active,
          priority: row.priority,
        },
        id,
        { ...configurationRevision.options(), ...withdrawal.options() }
      );
    else if (resource.value === 'teams') {
      const attributes = { name: row.name, description: row.description };
      if (id) await TeamsAPI.update(id, attributes);
      else await TeamsAPI.create(attributes);
    }
    if (version !== generation) return;
    dialog.value.close();
    if (registered && canPublish.value && lineDesk.value) {
      localView.value = false;
      emit('changed', 'queue-sync');
      await nextTick();
      if (version === generation) lines.value?.prepareQueue(registered);
    } else emit('changed');
    await load();
  } catch (error) {
    if (version === generation) {
      if (withdrawal.handleError(error)) return;
      withdrawal.clear();
      if (configurationRevision.handleError(error)) return;
      const inactiveQueue = error.response?.data?.error === 'inactive_queue';
      const ineligibleMember =
        error.response?.data?.error === 'ineligible_member';
      const memberScopeMismatch =
        error.response?.data?.error === 'member_scope_mismatch';
      invalidAttributes.value = error.response?.data?.attributes || [];
      if (inactiveQueue) {
        invalidAttributes.value = ['queue_id'];
        formError.value = [
          label('QUEUE'),
          label('INACTIVE'),
          label('SAVE_ERROR'),
        ].join(' · ');
      } else if (ineligibleMember) {
        invalidAttributes.value = ['account_user_id'];
        formError.value = t('JRC_CONTACT_CENTER.ACCESS.ENROLLMENT_BLOCKED');
      } else if (memberScopeMismatch) {
        invalidAttributes.value = ['account_user_id', 'queue_id'];
        formError.value = t('JRC_CONTACT_CENTER.ACCESS.ENROLLMENT_SCOPE');
      } else if (
        key.value === 'closures' &&
        error.response?.data?.error === 'conflicting_acw_rules'
      ) {
        formError.value = t('JRC_CONTACT_CENTER.ACW_RULES.CONFLICT');
      } else if (
        key.value === 'closures' &&
        error.response?.data?.error === 'invalid_acw_rules'
      ) {
        formError.value = t('JRC_CONTACT_CENTER.ACW_RULES.INVALID');
      } else {
        formError.value =
          error.response?.data?.message ||
          error.response?.data?.error ||
          error.message ||
          label('SAVE_ERROR');
      }
    }
  } finally {
    saving.value = false;
  }
};
watch([() => props.accountId, key, administrationAuthority], () => {
  localView.value = false;
  showQueues.value = false;
});
async function registerVoiceQueue(unitId) {
  if (!canEdit.value || !queueList.value || !canPublish.value) return;
  localView.value = true;
  await nextTick();
  if (!canEdit.value || !queueList.value || !localView.value) return;
  await open();
  if (resource.value === 'queues' && !editing.value && localView.value) {
    registering.value = true;
    draft.value.unit_id = unitId;
  }
}
function onCatalogChange() {
  load();
  if (key.value === 'queues') emit('changed', 'queue-sync');
}
const closeRoleEditor = async () => {
  if (savingRole.value) return;
  dialog.value.close();
  emit('changed');
  await load();
};
watch(
  [
    () => props.accountId,
    resource,
    deskRead,
    permissionScope,
    page,
    () => queryValue('q'),
    () => queryValue('status'),
    () => queueFilter.value?.id,
    administrationAuthority,
  ],
  () => {
    q.value = queryValue('q') || '';
    status.value = queryValue('status') || '';
    dialog.value?.close();
    load();
  },
  { immediate: true }
);
watch(
  () => draft.value.settings?.issuer_company_id,
  company => {
    if (resource.value !== 'units') return;
    const unit = props.context.corporate.units.find(
      row => String(row.id) === String(draft.value.settings.business_unit_id)
    );
    if (unit && String(unit.company_id) !== String(company))
      draft.value.settings.business_unit_id = '';
  }
);
onBeforeUnmount(() => {
  generation += 1;
});
</script>

<template>
  <RouterLink
    v-if="['pabx', 'numbers'].includes(key) && context.operator"
    :to="{
      name: 'jrc_contact_center_admin_section',
      params: { accountId, section: 'operator' },
    }"
    class="mb-3 inline-flex items-center gap-2 rounded-lg border border-blue-200 bg-white px-3 py-2 font-medium text-blue-800"
  >
    <span class="i-lucide-building-2 size-4" />
    {{ t('JRC_CONTACT_CENTER.ADMIN.CARDS.operator.NAME') }}
  </RouterLink>
  <BrdSuite
    v-if="
      context.capabilities.administer &&
      context.capabilities.configure &&
      ['pabx', 'audio', 'hours'].includes(key)
    "
    :key="'brd' + accountId + key + administrationAuthority"
    :account-id="accountId"
    :resource="key"
  />
  <PabxLineDesk
    v-if="remoteLines"
    :key="accountId + key + administrationAuthority"
    ref="lines"
    :account-id="accountId"
    :resource="key"
    :can-administer="context.capabilities.administer === true"
    :can-register="canEdit && queueList"
    :can-monitor="
      context.capabilities.monitor === true &&
      context.capabilities.configure === true
    "
    :writable="canPublish"
    @changed="onCatalogChange"
    @local="localView = true"
    @register="registerVoiceQueue"
  />
  <button
    v-else-if="lineDesk"
    type="button"
    data-show-remote
    class="mb-3 inline-flex items-center gap-2 rounded-lg bg-blue-700 px-4 py-2 text-sm font-semibold text-white"
    @click="localView = false"
  >
    <span class="i-lucide-arrow-left size-4" />
    {{ catalogLabel('RETURN') }}
  </button>
  <PabxCatalog
    v-else-if="syncCard"
    :key="key + administrationAuthority"
    :account-id="accountId"
    :fixed-resource="key"
    :can-administer="context.capabilities.administer === true"
    class="mb-4"
    @changed="onCatalogChange"
  />
  <ExtensionDesk
    v-if="key === 'extensions' && !remoteLines"
    :key="administrationAuthority"
    :account-id="accountId"
    :rows="items"
    :loading="loading"
    :failed="failed"
    :writable="canPublish"
    @retry="load"
  />
  <section
    v-else-if="!remoteLines"
    class="min-w-0 space-y-4 text-[#081950] dark:text-blue-50"
    :class="
      routingEditor || queueDesk
        ? ''
        : 'rounded-2xl border border-[#bfd1f7] bg-gradient-to-br from-white to-[#f5f8ff] p-4 shadow-[0_3px_10px_#174fc522] sm:p-5 dark:border-blue-900 dark:from-[#142749] dark:to-[#101d38]'
    "
    data-administration-section
  >
    <div
      v-if="!queueDesk && (!routingEditor || canEdit || canConfigureAcw)"
      class="flex flex-wrap items-center justify-between gap-3"
    >
      <h2
        class="text-xl font-extrabold tracking-tight text-[#071451] dark:text-blue-50"
      >
        {{ title }}
      </h2>
      <button
        v-if="canEdit || canConfigureAcw"
        type="button"
        class="rounded-lg bg-n-brand px-4 py-2 text-sm font-semibold text-white"
        data-create
        :disabled="opening || loading || saving || savingMembers"
        @click="open()"
      >
        {{ label(key === 'closures' ? 'CONFIGURE' : 'CREATE') }}
      </button>
    </div>
    <p v-if="!routingEditor && !queueDesk" class="text-sm text-n-slate-11">
      {{ label('LOCAL_ONLY') }}
    </p>
    <PabxPublication
      v-if="routingEditor"
      :key="key + administrationAuthority"
      :routing-read-only="!context.capabilities?.publish"
      :account-id="accountId"
      :resource="key"
    >
      <template #routing="{ flow }">
        <PabxRoutingDesk :resource="key" :flow="flow" :account-id="accountId" />
      </template>
    </PabxPublication>
    <button
      v-if="key === 'numbers' && routingEditor && (deskList || !pending)"
      type="button"
      class="inline-flex items-center gap-2 text-sm font-semibold text-blue-700 dark:text-blue-300"
      :aria-expanded="showQueues"
      @click="showQueues = !showQueues"
    >
      <span
        :class="showQueues ? 'i-lucide-chevron-up' : 'i-lucide-chevron-down'"
        class="size-4"
      />
      {{ t('JRC_CONTACT_CENTER.NUMBER_DESK.QUEUES') }}
    </button>
    <PabxPublication
      v-if="
        ['audio', 'hours'].includes(key) &&
        context.capabilities?.configuration_global &&
        context.capabilities?.administer &&
        context.capabilities?.publish
      "
      :key="administrationAuthority"
      :account-id="accountId"
      :resource="key"
    />
    <PabxCatalog
      v-if="key === 'pabx' && context.capabilities?.configuration_global"
      :key="administrationAuthority"
      :account-id="accountId"
      :can-administer="context.capabilities.administer === true"
      @changed="emit('changed')"
    />
    <p v-if="opening" role="status" class="text-sm text-n-slate-11">
      {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
    </p>
    <p
      v-if="!routingEditor && pending && key !== 'audio'"
      role="status"
      class="rounded-xl border border-n-amber-6 bg-n-amber-2 p-4 text-sm text-n-amber-11"
    >
      {{ label(card.local_state ? 'LOCAL_PROVIDER_PENDING' : 'PENDING') }}
    </p>
    <p
      v-if="deskRead && key === 'numbers' && !routingEditor"
      class="text-sm text-n-slate-11"
    >
      {{ label('NUMBER_QUEUES') }}
    </p>
    <p v-if="deskRead && key === 'recordings'" class="text-sm text-n-slate-11">
      {{ label('POLICY_ONLY') }}
    </p>
    <p v-if="deskRead && key === 'permissions'" class="text-sm text-n-slate-11">
      {{ label('DIRECTORY_ONLY') }}
    </p>
    <p v-if="deskRead && key === 'approvals'" class="text-sm text-n-slate-11">
      {{ label('APPROVAL_SCOPE') }}
    </p>
    <RouterLink
      v-if="key === 'recordings' && context.capabilities.recordings_view"
      :to="{
        name: 'jrc_contact_center_recordings',
        params: { accountId },
        query: deskQuery(route),
      }"
      class="inline-flex min-h-10 items-center rounded-xl border border-blue-700 bg-gradient-to-b from-blue-600 to-blue-800 px-4 py-2 text-sm font-semibold !text-white shadow-sm hover:from-blue-700 focus-visible:ring-2 focus-visible:ring-blue-400"
      data-native-recordings-entry
    >
      {{ label('OPEN_RECORDINGS') }}
    </RouterLink>
    <CalendarLibrary
      v-if="key === 'hours' && context.capabilities.configure"
      :account-id="accountId"
      :context="context"
    />
    <PauseOperationalWorkspace
      v-if="key === 'pauses' && !deskRead"
      :account-id="accountId"
      :context="context"
      @changed="emit('changed')"
    />
    <p v-if="key === 'closures'" class="text-sm text-n-slate-11">
      {{ label('ACW_SCOPE') }}
    </p>
    <p
      v-if="key === 'closures' && !canConfigureAcw && !deskRead"
      class="text-sm text-n-amber-11"
    >
      {{ label('ACW_GLOBAL_DENIED') }}
    </p>
    <RouterLink
      v-if="
        key === 'pabx' &&
        (context.capabilities?.configure === true ||
          context.capabilities?.supervise === true)
      "
      :to="{
        name: 'jrc_contact_center_pabx_configuration',
        params: { accountId },
        query: deskQuery(route),
      }"
      class="inline-flex min-h-10 items-center rounded-xl border border-blue-700 bg-gradient-to-b from-blue-600 to-blue-800 px-4 py-2 text-sm font-semibold !text-white shadow-sm hover:from-blue-700 focus-visible:ring-2 focus-visible:ring-blue-400"
      data-native-pabx-observations-link
    >
      {{ t('JRC_CONTACT_CENTER.NATIVE_PABX.TITLE') }}
    </RouterLink>
    <RouterLink
      v-if="key === 'pabx' && context.native_links?.pabx_settings"
      :to="{ name: 'ramal_settings', params: { accountId } }"
      class="inline-block rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
      data-native-pabx-settings
    >
      {{ label('NATIVE_PABX_SETTINGS') }}
    </RouterLink>
    <p
      v-if="key === 'permissions' || key === 'approvals'"
      class="text-sm text-n-slate-11"
    >
      {{ label('NATIVE_INTEGRATION') }}
    </p>
    <p
      v-if="
        ['permissions', 'approvals'].includes(key) &&
        !context.native_links?.[key] &&
        !(key === 'permissions' && canBrowseAccess)
      "
      class="text-sm text-n-amber-11"
    >
      {{ label('NATIVE_DENIED') }}
    </p>
    <p
      v-if="key === 'closures' && failed"
      role="alert"
      class="text-sm text-n-ruby-11"
    >
      {{ t('JRC_CONTACT_CENTER.COMMON.ERROR') }}
    </p>
    <RouterLink
      v-if="
        key === 'permissions' && !deskRead && context.native_links?.permissions
      "
      :to="{ name: 'custom_roles_list', params: { accountId } }"
      class="inline-block text-sm text-n-blue-11"
    >
      {{ label('NATIVE_PERMISSIONS') }}
    </RouterLink>
    <RouterLink
      v-if="key === 'approvals' && context.native_links?.approvals"
      :to="{
        name: 'jrc_approvals',
        params: { accountId },
        query: { module_key: 'contact_center' },
      }"
      data-native-contact-center-approvals
      class="inline-flex items-center rounded-xl bg-gradient-to-b from-blue-600 to-blue-800 px-4 py-2 text-sm font-semibold !text-white shadow-md"
    >
      {{ label('NATIVE_APPROVALS') }}
    </RouterLink>
    <nav
      v-if="key === 'permissions' && canBrowseAccess"
      class="flex flex-wrap gap-1 rounded-xl border border-blue-100 bg-n-solid-2 p-1 shadow-sm dark:border-blue-800"
      :aria-label="t('JRC_CONTACT_CENTER.ACCESS.SUBJECT')"
    >
      <button
        v-for="scope in scopes"
        :key="scope"
        type="button"
        :disabled="scope === 'profiles' && !canEditRoles"
        :aria-pressed="permissionScope === scope"
        class="min-h-11 flex-1 rounded-lg border px-3 py-2 text-sm font-semibold focus-visible:ring-2 focus-visible:ring-blue-600"
        :class="
          permissionScope === scope
            ? 'border-blue-700 bg-gradient-to-b from-[#006ee9] to-[#0037cf] text-white shadow-md'
            : 'border-blue-100 bg-blue-50 text-blue-900 hover:bg-blue-100 dark:border-blue-800 dark:bg-blue-950 dark:text-blue-100'
        "
        :data-permission-scope="scope"
        @click="permissionScope = scope"
      >
        <span
          aria-hidden="true"
          class="mr-1 inline-block size-4 align-middle"
          :class="
            {
              profiles: 'i-lucide-badge-check',
              teams: 'i-lucide-users',
              users: 'i-lucide-user-round',
            }[scope]
          "
        />
        {{ t(`JRC_CONTACT_CENTER.ACCESS.${scope.toUpperCase()}`) }}
      </button>
    </nav>
    <AuthorityAssignments
      v-if="
        key === 'permissions' &&
        canBrowseAccess &&
        permissionScope !== 'profiles'
      "
      :account-id="accountId"
      :subject-type="permissionScope"
      :read-only="!context.native_links?.access_editor"
      @changed="emit('changed')"
    />
    <template v-if="canEditRoles && permissionScope === 'profiles'">
      <p v-if="loading" role="status" class="text-sm text-n-slate-11">
        {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
      </p>
      <p v-else-if="failed" role="alert" class="text-sm text-n-ruby-11">
        {{ t('JRC_CONTACT_CENTER.COMMON.ERROR') }}
      </p>
      <form
        v-else
        class="flex flex-wrap items-end gap-3"
        @submit.prevent="!deskRead && open(roleForReview)"
      >
        <label class="min-w-0 flex-1 text-sm">
          {{ label('NATIVE_ROLE') }}
          <select
            v-model="selectedRoleId"
            required
            class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
          >
            <option value="">{{ label('SELECT') }}</option>
            <option v-for="role in items" :key="role.id" :value="role.id">
              {{ role.name }}
            </option>
          </select>
        </label>
        <button
          v-if="!deskRead"
          type="submit"
          :disabled="!selectedRoleId || opening"
          class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11 disabled:opacity-40"
          data-edit-native-role
        >
          {{ label('EDIT_NATIVE_ROLE') }}
        </button>
        <button
          v-if="!deskRead"
          type="button"
          :disabled="opening"
          class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
          data-new-native-role
          @click="open()"
        >
          {{ label('NEW_NATIVE_ROLE') }}
        </button>
      </form>
      <template v-if="deskRead && roleForReview">
        <p class="text-sm text-n-slate-11">{{ label('PROFILE_GRANTED') }}</p>
        <NativeRolePermissions
          read-only
          :permissions="roleForReview.permissions"
          :model-value="roleForReview.permissions"
          :permission-label="permissionLabel"
        />
      </template>
    </template>
    <p
      v-if="
        key === 'permissions' &&
        context.native_links?.permissions &&
        !canEditRoles
      "
      class="text-sm text-n-amber-11"
    >
      {{ label('SCOPED_ROLE_READONLY') }}
    </p>
    <QueueDesk
      v-if="queueDesk"
      :summary="context.queue_summary"
      :tab="tab"
      :rows="tableRows"
      :labels="queueStrategyLabels"
      :editable="canEdit"
      :busy="loading || saving || opening"
      :failed="failed"
      :query="q"
      :status="status"
      :meta="meta"
      :page="page"
      @tab="tab = $event"
      @search="filterQueues"
      @create="open()"
      @edit="open"
      @links="seeParticipants"
      @page="changePage"
    >
      <template #default="{ row }">
        <TeamQueueSummary
          resource="queues"
          :record="row"
          :can-configure="context.capabilities.configure === true"
          :can-manage-teams="teamManage"
          :can-manage-supervision="context.native_links?.access_editor === true"
        />
      </template>
    </QueueDesk>
    <div
      v-if="queueDesk && !queueList"
      class="flex flex-wrap items-center gap-3"
    >
      <strong>{{ label('RESOURCES.' + tab) }} {{ queueFilter?.name }}</strong>
      <button
        v-if="canEdit"
        class="ml-auto rounded-lg bg-blue-700 px-4 py-2 text-sm font-semibold text-white"
        type="button"
        data-create
        :disabled="saving || opening || loading || savingMembers"
        @click="open()"
      >
        {{ label('CREATE') }}
      </button>
    </div>
    <PabxPublication
      v-if="
        key === 'queues' &&
        context.capabilities?.configuration_global &&
        context.capabilities?.administer &&
        context.capabilities?.publish
      "
      :key="administrationAuthority"
      :account-id="accountId"
      :resource="key"
    />
    <button
      v-if="canConfigureAcw"
      type="button"
      class="rounded-lg border border-n-blue-6 bg-n-blue-2 px-3 py-2 text-sm text-n-blue-11"
      data-manage-acw-forms
      @click="formsOpen = true"
    >
      {{ t('JRC_CONTACT_CENTER.ACW_FORMS.MANAGE') }}
    </button>
    <button
      v-if="canConfigureAcw"
      type="button"
      class="rounded-lg border border-n-blue-6 bg-n-blue-2 px-3 py-2 text-sm text-n-blue-11"
      data-manage-ending-reasons
      @click="reasonsOpen = true"
    >
      {{ t('JRC_CONTACT_CENTER.ENDING_REASONS.TITLE') }}
    </button>
    <button
      v-if="canConfigureScopedRules"
      type="button"
      class="rounded-lg border border-n-blue-6 bg-n-blue-2 px-3 py-2 text-sm text-n-blue-11"
      data-manage-scoped-ending-rules
      @click="automationOpen = true"
    >
      {{ t('JRC_CONTACT_CENTER.ENDING_AUTOMATIONS.TITLE') }}
    </button>
    <EndingScopedRuleEditor
      v-if="canConfigureScopedRules && automationOpen"
      :key="String(accountId)"
      :account-id="accountId"
      @close="automationOpen = false"
    />
    <EndingReasonCatalog
      v-if="canConfigureAcw && reasonsOpen"
      :key="String(accountId)"
      :account-id="accountId"
      @close="reasonsOpen = false"
    />
    <AudioFolderLibrary
      v-if="key === 'audio' && context.capabilities.configure"
      :key="String(accountId)"
      :account-id="accountId"
      :context="context"
    />
    <AcwFormLibrary
      v-if="canConfigureAcw && formsOpen"
      :key="String(accountId)"
      :account-id="accountId"
      @close="formsOpen = false"
    />
    <template
      v-if="
        !queueList &&
        (!routingEditor || showQueues) &&
        (deskList ||
          (!pending &&
            !['closures', 'permissions', 'approvals', 'pauses'].includes(key)))
      "
    >
      <form
        v-if="resource !== 'pabx'"
        class="flex flex-wrap items-end gap-3"
        @submit.prevent="search"
      >
        <label class="min-w-0 flex-1 text-sm text-n-slate-11"
          >{{ label('SEARCH')
          }}<input
            v-model="q"
            type="search"
            maxlength="100"
            class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
        /></label>
        <label
          v-if="local && !deskRead"
          class="text-sm text-n-slate-11"
          data-resource-status-filter
          >{{ label('STATUS')
          }}<select
            v-model="status"
            class="ml-2 rounded-lg border border-n-weak bg-n-solid-1 p-2"
          >
            <option value="">{{ label('ALL') }}</option>
            <option value="active">{{ label('ACTIVE') }}</option>
            <option value="inactive">{{ label('INACTIVE') }}</option>
          </select></label
        >
        <button
          type="submit"
          class="rounded-lg border border-n-blue-7 px-3 py-2 text-sm text-n-blue-11"
        >
          {{ label('FILTER') }}
        </button>
        <button
          type="button"
          class="px-3 py-2 text-sm text-n-slate-11"
          @click="clear"
        >
          {{ label('CLEAR') }}
        </button>
      </form>
      <p v-if="loading" role="status">
        {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
      </p>
      <p v-else-if="failed" role="alert" class="text-n-ruby-11">
        {{ t('JRC_CONTACT_CENTER.COMMON.ERROR') }}
      </p>
      <p v-else-if="!items.length" class="text-sm text-n-slate-11">
        {{ t('JRC_CONTACT_CENTER.COMMON.EMPTY') }}
      </p>
      <div v-else class="divide-y divide-n-weak">
        <article
          v-for="row in tableRows"
          :key="row.id || row.name"
          class="flex min-w-0 flex-wrap items-center justify-between gap-3 rounded-lg px-3 py-3 even:bg-blue-50/60 hover:bg-blue-100/70 dark:even:bg-blue-950/50 dark:hover:bg-blue-900/40"
          data-resource-row
          :data-resource-id="row.id"
        >
          <div class="min-w-0">
            <p class="break-words font-semibold text-n-slate-12">
              {{ row.displayName }}
            </p>
            <p class="break-words text-sm text-n-slate-11">{{ row.detail }}</p>
            <p v-if="deskRead && row.calendars" class="text-sm text-n-slate-11">
              {{ row.calendars.join(' · ') || label('NO_CALENDAR') }}
            </p>
            <p v-if="deskRead && row.version" class="text-sm text-n-slate-11">
              {{ label('LOCAL_VERSION') }} {{ row.version }}
            </p>
            <p
              v-if="deskRead && typeof row.policy_draft === 'boolean'"
              class="text-sm text-n-slate-11"
            >
              {{ label(row.policy_draft ? 'DRAFT_PRESENT' : 'NO_DRAFT') }}
            </p>
            <p
              v-if="resource === 'teams'"
              class="text-sm text-n-slate-11"
              data-team-source-status
            >
              {{
                row.cc_active === false
                  ? t('JRC_CONTACT_CENTER.ACCESS.TEAM_INACTIVE')
                  : t('JRC_CONTACT_CENTER.ACCESS.TEAM_ACTIVE')
              }}
            </p>
            <p
              v-if="resource === 'memberships'"
              class="text-sm text-n-slate-11"
            >
              {{
                label(row.participates ? 'PARTICIPATES' : 'NO_PARTICIPATION')
              }}
              <span v-if="row.supervises">
                {{ label('SEPARATOR') }}{{ label('SUPERVISES') }}
              </span>
              {{ label('SEPARATOR')
              }}{{ label(row.active ? 'ACTIVE' : 'INACTIVE') }}
            </p>
            <p v-if="resource === 'queues'" class="text-sm text-n-slate-11">
              {{ row.unit_name }}{{ label('SEPARATOR') }}
              {{
                ['voice', 'whatsapp'].includes(row.service_kind)
                  ? label(row.service_kind.toUpperCase())
                  : row.service_kind
              }}
            </p>
            <dl
              v-if="resource === 'queues' && (row.strategy || row.status)"
              class="mt-1 grid min-w-0 gap-2 text-sm text-n-slate-11 sm:grid-cols-2"
              data-queue-summary
            >
              <div v-if="row.strategy" class="min-w-0">
                <dt class="font-medium">
                  {{ t('JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.STRATEGY') }}
                </dt>
                <dd class="break-words" data-queue-strategy>
                  {{ queueStrategyLabels.get(row.strategy) ?? row.strategy }}
                </dd>
              </div>
              <div v-if="row.status" class="min-w-0">
                <dt class="font-medium">{{ label('STATUS') }}</dt>
                <dd class="break-words" data-queue-status>
                  {{ queueStatusLabels.get(row.status) ?? row.status }}
                </dd>
              </div>
            </dl>
            <TeamQueueSummary
              v-if="!deskRead && ['teams', 'queues'].includes(resource)"
              :resource="resource"
              :record="row"
              :can-configure="context.capabilities.configure === true"
              :can-manage-teams="teamManage"
              :can-manage-supervision="
                context.native_links?.access_editor === true
              "
            />
            <p v-if="resource === 'extensions'" class="text-sm text-n-slate-11">
              {{
                label(row.enabled ? 'EXTENSION_ENABLED' : 'EXTENSION_DISABLED')
              }}
              {{ label('SEPARATOR') }}
              {{
                label(
                  row.configured ? 'CREDENTIAL_READY' : 'CREDENTIAL_MISSING'
                )
              }}
            </p>
          </div>
          <TeamSupervisionEditor
            v-if="
              resource === 'teams' &&
              context.capabilities.configure &&
              context.native_links?.access_editor
            "
            :account-id="accountId"
            :team-id="String(row.id)"
            :team-name="row.name"
            @changed="load"
            @denied="load"
          />
          <TeamQueueLinksEditor
            v-if="
              resource === 'teams' &&
              context.capabilities.configure &&
              context.native_links?.access_editor
            "
            :account-id="accountId"
            :team-id="String(row.id)"
            :team-name="row.name"
            @changed="load"
            @denied="load"
          />
          <button
            v-if="resource === 'teams' && context.native_links?.access_editor"
            type="button"
            class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
            data-manage-team-authority
            @click="openTeamAuthority(row)"
          >
            {{ t('JRC_CONTACT_CENTER.ACCESS.MANAGE_TEAM_SOURCE') }}
          </button>
          <button
            v-if="canEdit"
            type="button"
            class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
            data-edit
            @click="open(row)"
          >
            {{ label('EDIT') }}
          </button>
          <button
            v-if="
              key === 'events' &&
              row.status === 'failed' &&
              row.signature_verified &&
              context.capabilities.control
            "
            type="button"
            :disabled="saving"
            class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11"
            @click="reprocess(row)"
          >
            {{ label('REPROCESS') }}
          </button>
        </article>
      </div>
      <nav
        v-if="meta.pages > 1"
        class="flex flex-wrap items-center gap-3"
        :aria-label="label('PAGINATION')"
      >
        <button
          type="button"
          :disabled="page <= 1 || loading"
          class="rounded-lg border border-n-weak p-2 disabled:opacity-40"
          @click="changePage(page - 1)"
        >
          {{ label('PREVIOUS') }}
        </button>
        <span class="text-sm"
          >{{ label('TOTAL') }} {{ meta.total }} · {{ label('PAGE') }}
          {{ page }} / {{ meta.pages }}</span
        >
        <button
          type="button"
          :disabled="page >= meta.pages || loading"
          class="rounded-lg border border-n-weak p-2 disabled:opacity-40"
          @click="changePage(page + 1)"
        >
          {{ label('NEXT') }}
        </button>
      </nav>
    </template>
    <Dialog
      ref="dialog"
      contained
      overflow-y-auto
      :title="configurationTitle"
      :confirm-button-label="label(resource === 'teams' ? 'SAVE_TEAM' : 'SAVE')"
      :cancel-button-label="label('CANCEL')"
      :disable-confirm-button="
        saving ||
        savingMembers ||
        teamSectionBusy ||
        !configurationSaveAllowed()
      "
      :is-loading="saving"
      :dismissible="
        !saving && !savingMembers && !savingRole && !teamSectionBusy
      "
      :show-cancel-button="
        key !== 'permissions' && !saving && !savingMembers && !teamSectionBusy
      "
      :close-on-click-outside="false"
      :use-form="key !== 'permissions'"
      :show-confirm-button="
        key !== 'permissions' &&
        (resource !== 'teams' || teamEditorTab === 'general')
      "
      :width="canEditRoles || (resource === 'teams' && editing) ? '5xl' : '2xl'"
      @confirm="save"
      @close="
        configurationRevision.capture(null);
        withdrawal.clear();
        teamWithdrawal.clear();
        teamVisitedTabs = [];
        teamSectionBusy = false;
      "
    >
      <NativeRoleEditor
        v-if="canEditRoles"
        :roles="items"
        :selected-role="editing"
        @busy="savingRole = $event"
        @close="closeRoleEditor"
      />
      <div v-else class="grid min-w-0 gap-4 text-n-slate-12 sm:grid-cols-2">
        <div
          v-if="resource === 'teams' && editing"
          role="tablist"
          :aria-label="configurationTitle"
          class="grid min-w-0 grid-cols-2 gap-2 sm:col-span-2 sm:grid-cols-3 lg:grid-cols-6"
          data-team-configuration-tabs
        >
          <button
            v-for="(entry, index) in teamEditorTabs"
            :id="`team-${editing.id}-${entry.key}-tab`"
            :key="entry.key"
            type="button"
            role="tab"
            :aria-selected="teamEditorTab === entry.key"
            :aria-controls="`team-${editing.id}-${entry.key}-panel`"
            :tabindex="teamEditorTab === entry.key ? 0 : -1"
            :disabled="saving || savingMembers || teamSectionBusy"
            :data-team-tab="entry.key"
            class="min-w-0 flex-1 rounded-lg border border-n-blue-6 px-3 py-2 text-sm"
            :class="
              teamEditorTab === entry.key
                ? 'bg-gradient-to-b from-blue-600 to-blue-800 font-semibold text-white shadow-md'
                : 'bg-n-blue-2 text-n-blue-11'
            "
            @click="selectTeamTab(entry.key)"
            @keydown="moveTeamTab($event, index)"
          >
            {{ entry.label }}
          </button>
        </div>
        <ConfigurationRevisionConflict
          :state="configurationRevision.state"
          :draft="draft"
          :resource="resource"
          :reviewed="configurationRevision.reviewed()"
          @reload="configurationRevision.reload"
          @review="configurationRevision.review"
        />
        <QueueWithdrawalConfirmation
          v-if="withdrawal.state.review || withdrawal.state.error"
          :state="withdrawal.state"
          @confirm="withdrawal.state.confirmed = $event"
        />
        <p
          v-if="formError"
          role="alert"
          class="break-words text-sm text-n-ruby-11 sm:col-span-2"
        >
          {{ formError }}
        </p>
        <template v-if="key === 'closures'">
          <AcwRulesEditor
            v-if="Array.isArray(draft.voice_rules)"
            v-model="draft.voice_rules"
            v-model:bindings="draft.voice_form_bindings"
            :reason-catalog="draft.voice_reason_catalog"
            :account-id="accountId"
            :disabled="saving"
          />
          <label
            v-for="channel in ['voice', 'whatsapp']"
            :key="channel"
            class="text-sm"
            >{{ label(channel.toUpperCase())
            }}<input
              v-model="draft[channel]"
              :name="channel"
              required
              pattern="[0-9]{2}:[0-5][0-9]"
              :placeholder="label('TIME_FORMAT')"
              class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
          /></label>
          <label class="flex items-center gap-2 text-sm sm:col-span-2"
            ><input v-model="draft.voice_required" type="checkbox" />{{
              label('VOICE_REQUIRED')
            }}</label
          >
        </template>
        <template v-else-if="resource === 'memberships'">
          <div class="text-sm">
            <label for="cc-membership-queue">{{ label('QUEUE') }}</label>
            <select
              id="cc-membership-queue"
              v-model="draft.queue_id"
              name="queue_id"
              :aria-invalid="invalid('queue_id')"
              required
              class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
            >
              <option value="">{{ label('SELECT') }}</option>
              <option
                v-for="row in context.queues"
                :key="row.id"
                :value="row.id"
              >
                {{ row.name }}
              </option>
            </select>
          </div>
          <div class="text-sm">
            <label for="cc-membership-account-user">{{ label('AGENT') }}</label>
            <select
              id="cc-membership-account-user"
              v-model="draft.account_user_id"
              name="account_user_id"
              :aria-invalid="invalid('account_user_id')"
              required
              class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
            >
              <option value="">{{ label('SELECT') }}</option>
              <option
                v-for="row in agents"
                :key="row.account_user_id"
                :value="row.account_user_id"
                :disabled="
                  row.eligible === false &&
                  String(row.account_user_id) !==
                    String(editing?.account_user_id)
                "
              >
                {{ row.name }}
                {{
                  row.eligible === false
                    ? ` · ${t('JRC_CONTACT_CENTER.ACCESS.ENROLLMENT_UNAVAILABLE')}`
                    : ''
                }}
              </option>
            </select>
          </div>
          <label class="flex items-center gap-2 text-sm"
            ><input
              v-model="draft.participates"
              type="checkbox"
              :required="!draft.supervises"
            />{{ label('PARTICIPATES') }}</label
          >
          <label class="flex items-center gap-2 text-sm"
            ><input
              v-model="draft.supervises"
              type="checkbox"
              :required="!draft.participates"
            />{{ label('SUPERVISES') }}</label
          >
          <label class="flex items-center gap-2 text-sm"
            ><input v-model="draft.active" type="checkbox" />{{
              label('ACTIVE')
            }}</label
          >
        </template>
        <div
          v-else
          v-show="resource !== 'teams' || teamEditorTab === 'general'"
          :id="
            resource === 'teams' && editing
              ? `team-${editing.id}-general-panel`
              : undefined
          "
          :role="resource === 'teams' && editing ? 'tabpanel' : undefined"
          :aria-labelledby="
            resource === 'teams' && editing
              ? `team-${editing.id}-general-tab`
              : undefined
          "
          class="grid min-w-0 gap-4 sm:col-span-2 sm:grid-cols-2"
        >
          <label class="text-sm"
            >{{ label('NAME')
            }}<input
              v-model="draft.name"
              name="name"
              :aria-invalid="invalid('name')"
              required
              maxlength="120"
              class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
          /></label>
          <template v-if="resource !== 'teams'">
            <label class="text-sm"
              >{{ label('CODE')
              }}<input
                v-model="draft.code"
                name="code"
                :aria-invalid="invalid('code')"
                required
                maxlength="80"
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
            /></label>
          </template>
          <template v-if="resource === 'teams'">
            <label class="text-sm sm:col-span-2"
              >{{ label('DESCRIPTION_FIELD')
              }}<textarea
                v-model="draft.description"
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              />
            </label>
          </template>
          <template v-if="resource === 'queues'">
            <p
              v-if="registering"
              class="rounded-lg bg-blue-50 p-3 text-sm text-blue-900"
            >
              {{ catalogLabel('QUEUE_LOCAL_FIRST') }}
            </p>
            <template v-else-if="draft.service_kind === 'voice'">
              <label v-if="canMapBrdQueue" class="text-sm">
                {{ label('BRD_QUEUE') }}
                <input
                  v-model="brdQueueId"
                  name="external_ref"
                  inputmode="numeric"
                  maxlength="15"
                  pattern="[1-9][0-9]{0,14}"
                  :aria-invalid="invalid('external_ref')"
                  class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
                />
                <span class="text-xs">{{ label('BRD_QUEUE_HINT') }}</span>
              </label>
              <p v-else>{{ label('BRD_QUEUE_RESERVED') }}</p>
            </template>
            <label class="text-sm"
              >{{ label('UNIT')
              }}<select
                v-model="draft.unit_id"
                name="unit_id"
                :aria-invalid="invalid('unit_id')"
                required
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              >
                <option value="">{{ label('SELECT') }}</option>
                <option
                  v-for="row in context.units"
                  :key="row.id"
                  :value="row.id"
                >
                  {{ row.name }}
                </option>
              </select></label
            >
          </template>
          <template v-if="resource === 'units'">
            <label class="text-sm"
              >{{ label('KIND')
              }}<select
                v-model="draft.kind"
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              >
                <option
                  v-for="kind in ['sac', 'finance', 'coe', 'administrative']"
                  :key="kind"
                  :value="kind"
                >
                  {{ t(`JRC_CONTACT_CENTER.SETTINGS.KINDS.${kind}`) }}
                </option>
              </select></label
            >
            <label class="text-sm"
              >{{ label('TIMEZONE')
              }}<input
                v-model="draft.timezone"
                name="timezone"
                :aria-invalid="invalid('timezone')"
                required
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
            /></label>
            <label class="text-sm"
              >{{ label('COMPANY')
              }}<select
                v-model="draft.settings.issuer_company_id"
                name="issuer_company_id"
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              >
                <option value="">{{ label('SELECT') }}</option>
                <option
                  v-for="row in context.corporate.companies"
                  :key="row.id"
                  :value="row.id"
                >
                  {{ row.name }}
                </option>
              </select></label
            >
            <label class="text-sm"
              >{{ label('BUSINESS_UNIT')
              }}<select
                v-model="draft.settings.business_unit_id"
                name="business_unit_id"
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              >
                <option value="">{{ label('SELECT') }}</option>
                <option
                  v-for="row in context.corporate.units.filter(
                    unit =>
                      String(unit.company_id) ===
                      String(draft.settings.issuer_company_id)
                  )"
                  :key="row.id"
                  :value="row.id"
                >
                  {{ row.name }}
                </option>
              </select></label
            >
          </template>
          <template v-if="resource !== 'teams'">
            <label class="text-sm"
              >{{ label('STATUS')
              }}<select
                v-model="draft.status"
                class="mt-1 w-full rounded-lg border border-n-weak bg-n-solid-1 p-2"
              >
                <option value="active">{{ label('ACTIVE') }}</option>
                <option value="inactive">{{ label('INACTIVE') }}</option>
              </select></label
            >
          </template>
        </div>
        <fieldset
          v-if="resource === 'teams' && editing"
          v-show="teamEditorTab === 'members'"
          :id="`team-${editing.id}-members-panel`"
          role="tabpanel"
          :aria-labelledby="`team-${editing.id}-members-tab`"
          class="space-y-3 rounded-xl border border-n-weak p-3 sm:col-span-2"
          :disabled="saving || savingMembers"
        >
          <legend class="px-1 text-sm font-semibold text-n-slate-12">
            {{ label('TEAM_MEMBERS') }}
          </legend>
          <p class="text-sm text-n-slate-11">{{ label('TEAM_SCOPE') }}</p>
          <div class="max-h-48 space-y-2 overflow-y-auto">
            <label
              v-for="agent in agents"
              :key="agent.user_id"
              class="flex items-center gap-2 text-sm"
            >
              <input
                v-model="teamMemberIds"
                type="checkbox"
                :value="agent.user_id"
                :data-team-member="agent.user_id"
                @change="membersSaved = false"
              />
              {{ agent.name }}
            </label>
          </div>
          <button
            type="button"
            :disabled="!teamWithdrawal.canSave.value"
            class="rounded-lg border border-n-blue-6 px-3 py-2 text-sm text-n-blue-11 disabled:opacity-40"
            data-save-team-members
            @click="saveTeamMembers"
          >
            {{ label('SAVE_TEAM_MEMBERS') }}
          </button>
          <TeamRosterWithdrawalConfirmation
            v-if="teamWithdrawal.state.review || teamWithdrawal.state.error"
            :state="teamWithdrawal.state"
            :busy="savingMembers"
            @confirm="teamWithdrawal.state.confirmed = $event"
          />
          <p v-if="savingMembers" role="status" class="text-sm text-n-slate-11">
            {{ t('JRC_CONTACT_CENTER.COMMON.LOADING') }}
          </p>
          <p
            v-if="membersSaved && !savingMembers"
            role="status"
            class="text-sm text-n-teal-11"
          >
            {{ label('TEAM_MEMBERS_SAVED') }}
          </p>
        </fieldset>
        <section
          v-if="
            resource === 'teams' &&
            editing &&
            context.native_links?.access_editor
          "
          v-show="teamEditorTab === 'queues'"
          :id="`team-${editing.id}-queues-panel`"
          role="tabpanel"
          :aria-labelledby="`team-${editing.id}-queues-tab`"
          class="min-w-0 sm:col-span-2"
        >
          <TeamQueueLinksPanel
            v-if="teamVisitedTabs.includes('queues')"
            :account-id="accountId"
            :team-id="String(editing.id)"
            @busy="teamSectionBusy = $event"
            @changed="load"
            @denied="
              dialog.close();
              load();
            "
          />
        </section>
        <section
          v-if="
            resource === 'teams' &&
            editing &&
            context.native_links?.access_editor
          "
          v-show="teamEditorTab === 'supervision'"
          :id="`team-${editing.id}-supervision-panel`"
          role="tabpanel"
          :aria-labelledby="`team-${editing.id}-supervision-tab`"
          class="min-w-0 sm:col-span-2"
        >
          <TeamSupervisionEditor
            v-if="teamVisitedTabs.includes('supervision')"
            :account-id="accountId"
            :team-id="String(editing.id)"
            :team-name="editing.name"
            embedded
            @busy="teamSectionBusy = $event"
            @changed="load"
            @denied="
              dialog.close();
              load();
            "
          />
        </section>
        <template
          v-if="
            resource === 'teams' &&
            editing &&
            context.native_links?.access_editor
          "
        >
          <section
            v-for="policyMode in ['hours', 'distribution']"
            v-show="teamEditorTab === policyMode"
            :id="`team-${editing.id}-${policyMode}-panel`"
            :key="policyMode"
            role="tabpanel"
            :aria-labelledby="`team-${editing.id}-${policyMode}-tab`"
            class="min-w-0 sm:col-span-2"
          >
            <TeamQueuePolicies
              v-if="teamVisitedTabs.includes(policyMode)"
              :account-id="accountId"
              :team-id="String(editing.id)"
              :mode="policyMode"
              @denied="
                dialog.close();
                load();
              "
            />
          </section>
        </template>
        <p
          v-if="resource === 'teams' && !editing"
          class="text-sm text-n-slate-11 sm:col-span-2"
        >
          {{ label('TEAM_SAVE_FIRST') }}
        </p>
      </div>
    </Dialog>
    <RecordingPolicyDraftEditor
      v-if="
        ['general', 'recordings'].includes(key) &&
        context.capabilities.configure
      "
      :account-id="accountId"
      :context="context"
      @changed="key === 'general' && load()"
    />
  </section>
</template>
