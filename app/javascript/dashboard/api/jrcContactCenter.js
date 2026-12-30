/* global axios */

const base = accountId => {
  const value = String(accountId);
  if (
    !/^[1-9]\d*$/.test(value) ||
    /[^0-9]/.test(value) ||
    !Number.isSafeInteger(Number(value))
  ) {
    throw new Error('Invalid account context');
  }
  return `/api/v1/accounts/${value}/jrc_contact_center`;
};

const catalogParams = (resource, params) => {
  const query = { ...params };
  if (resource === 'numbers' && query.unit_id) query.display_did = 1;
  if (query.page && ['hours', 'numbers', 'ivr'].includes(resource)) {
    query.include_routing = 1;
  }
  return query;
};

const recordIdentity = id => {
  const value = String(id);
  if (typeof id === 'number' && !Number.isSafeInteger(id))
    throw new Error('Invalid local record identity');
  if (
    !/^[1-9]\d{0,18}$/.test(value) ||
    /[^0-9]/.test(value) ||
    (value.length === 19 && value > '9223372036854775807')
  )
    throw new Error('Invalid local record identity');
  return value;
};
const ivrPath = (accountId, id) =>
  `${base(accountId)}/ivr_drafts/${recordIdentity(id)}`;
const audioInspectionPath = (accountId, assetId, versionId) =>
  `${base(accountId)}/audio_assets/${recordIdentity(assetId)}/versions/${recordIdentity(versionId)}/inspections`;
const ivrRevision = revision => {
  if (!Number.isInteger(revision) || revision < 1 || revision > 2147483647)
    throw new Error('Invalid local IVR revision');
  return revision;
};

const calendarIdentity = value => {
  if (
    typeof value !== 'string' ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(
      value
    )
  )
    throw new Error('Invalid local calendar identity');
  return value;
};

const speechPath = (accountId, key) => {
  if (
    typeof key !== 'string' ||
    !/^[a-zA-Z0-9][a-zA-Z0-9:_-]{15,99}$/.test(key)
  )
    throw new Error('Invalid institutional speech request');
  return `${base(accountId)}/audio_synthesis/${encodeURIComponent(key)}`;
};

export default {
  connectOperator: (accountId, body, signal) =>
    axios.post(`${base(accountId)}/brd_operations/session`, body, {
      signal,
      timeout: 30000,
    }),
  disconnectOperator: (accountId, unitId, handle) =>
    axios.delete(`${base(accountId)}/brd_operations/session`, {
      data: { unit_id: recordIdentity(unitId), operator_session: handle },
      timeout: 10000,
    }),
  brdOperations: (accountId, unitId, signal) =>
    axios.get(`${base(accountId)}/brd_operations`, {
      params: unitId ? { unit_id: recordIdentity(unitId) } : {},
      signal,
      timeout: 20000,
    }),
  runBrdOperation: (accountId, body, signal) =>
    axios.post(`${base(accountId)}/brd_operations`, body, {
      signal,
      timeout: 90000,
    }),
  institutionalSpeechConfiguration: (accountId, unitId, signal) =>
    axios.get(`${base(accountId)}/audio_synthesis/configuration`, {
      params: { unit_id: recordIdentity(unitId) },
      signal,
      timeout: 20000,
    }),
  generateInstitutionalSpeech: (accountId, unitId, key, parameters) =>
    axios.post(
      `${base(accountId)}/audio_synthesis`,
      {
        unit_id: recordIdentity(unitId),
        institutional_speech_key: key,
        institutional_speech_parameters: parameters,
      },
      { timeout: 90000 }
    ),
  institutionalSpeechRequest: (accountId, unitId, key) =>
    axios.get(speechPath(accountId, key), {
      params: { unit_id: recordIdentity(unitId) },
      timeout: 20000,
    }),
  institutionalSpeechPreview: (accountId, unitId, key, signal) =>
    axios.get(`${speechPath(accountId, key)}/preview`, {
      params: { unit_id: recordIdentity(unitId) },
      responseType: 'blob',
      signal,
      timeout: 30000,
    }),
  cancelInstitutionalSpeech: (accountId, unitId, key) =>
    axios.delete(speechPath(accountId, key), {
      params: { unit_id: recordIdentity(unitId) },
      timeout: 20000,
    }),
  saveInstitutionalSpeech: (accountId, key, body) =>
    axios.post(`${speechPath(accountId, key)}/save`, body, { timeout: 90000 }),
  unitRecordingPolicyDraft: (accountId, unitId, options = {}) =>
    axios.get(
      `${base(accountId)}/unit_recording_policy_drafts/${recordIdentity(unitId)}`,
      { signal: options.signal, timeout: 20000 }
    ),
  updateUnitRecordingPolicyDraft: (accountId, unitId, draft, revision) =>
    axios.patch(
      `${base(accountId)}/unit_recording_policy_drafts/${recordIdentity(unitId)}`,
      { recording_policy_draft: draft, expected_revision: revision },
      { timeout: 20000 }
    ),
  reviewRecordingPolicySet: (accountId, unitId, input, options = {}) =>
    axios.post(
      `${base(accountId)}/unit_recording_policy_drafts/${recordIdentity(unitId)}/review`,
      input,
      { signal: options.signal, timeout: 20000 }
    ),
  recordingPolicyCriteria: (accountId, unitId, params, options = {}) =>
    axios.get(
      `${base(accountId)}/unit_recording_policy_drafts/${recordIdentity(unitId)}/criteria`,
      { params, signal: options.signal, timeout: 20000 }
    ),
  saveRecordingPolicySet: (accountId, unitId, input) =>
    axios.patch(
      `${base(accountId)}/unit_recording_policy_drafts/${recordIdentity(unitId)}`,
      input,
      { timeout: 20000 }
    ),
  recordingRelationshipActivities: (accountId, id, page = 1, options = {}) =>
    axios.get(
      `${base(accountId)}/recordings/${recordIdentity(id)}/relationship_activities`,
      {
        params: { page },
        signal: options.signal,
        timeout: 20000,
      }
    ),
  createRecordingRelationshipActivity: (accountId, id, input) =>
    axios.post(
      `${base(accountId)}/recordings/${recordIdentity(id)}/relationship_activities`,
      {
        relationship_activity: input,
      },
      { timeout: 20000 }
    ),
  recordingCustomerLink: (accountId, id, options = {}) =>
    axios.get(
      `${base(accountId)}/recordings/${recordIdentity(id)}/customer_link`,
      {
        signal: options.signal,
        timeout: 20000,
      }
    ),
  linkRecordingCustomer: (accountId, id, input) =>
    axios.post(
      `${base(accountId)}/recordings/${recordIdentity(id)}/customer_link`,
      {
        customer_link: input,
      },
      { timeout: 20000 }
    ),
  recordingTickets: (accountId, id, page = 1, options = {}) =>
    axios.get(`${base(accountId)}/recordings/${recordIdentity(id)}/tickets`, {
      params: { page },
      signal: options.signal,
      timeout: 20000,
    }),
  recordingTicketIntake: (accountId, id, options = {}) =>
    axios.get(
      `${base(accountId)}/recordings/${recordIdentity(id)}/ticket_intake`,
      {
        signal: options.signal,
        timeout: 20000,
      }
    ),
  recordingTasks: (accountId, id, page = 1) =>
    axios.get(`${base(accountId)}/recordings/${recordIdentity(id)}/tasks`, {
      params: { page },
    }),
  createRecordingTask: (accountId, id, input) =>
    axios.post(`${base(accountId)}/recordings/${recordIdentity(id)}/tasks`, {
      recording_task: input,
    }),
  manualEndingActions: (accountId, qualificationId, page = 1) =>
    axios.get(
      `${base(accountId)}/qualifications/${recordIdentity(qualificationId)}/ending_destinations`,
      { params: { page } }
    ),
  requestEndingDestination: (accountId, qualificationId, input) =>
    axios.post(
      `${base(accountId)}/qualifications/${recordIdentity(qualificationId)}/ending_destinations`,
      input
    ),
  retryEndingDestination: (accountId, qualificationId, attemptId, input) =>
    axios.post(
      `${base(accountId)}/qualifications/${recordIdentity(qualificationId)}/ending_destinations/${recordIdentity(attemptId)}/retry`,
      input
    ),
  retryEndingNotification: (
    accountId,
    qualificationId,
    deliveryId,
    review,
    options = {}
  ) =>
    axios.post(
      `${base(accountId)}/qualifications/${recordIdentity(qualificationId)}/ending_destinations/notifications/${recordIdentity(deliveryId)}/retry`,
      { review },
      options
    ),
  resumeEndingDestination: (accountId, qualificationId, attemptId, review) =>
    axios.post(
      `${base(accountId)}/qualifications/${recordIdentity(qualificationId)}/ending_destinations/${recordIdentity(attemptId)}/resume`,
      { review }
    ),
  endingAttemptHistory: (accountId, qualificationId, params = {}) =>
    axios.get(
      `${base(accountId)}/qualifications/${recordIdentity(qualificationId)}/ending_attempts`,
      {
        params: {
          page: params.page || 1,
          ...(params.history_contract === 2 ? { history_contract: 2 } : {}),
        },
      }
    ),
  runPendingEndingAttempt: (accountId, qualificationId, attemptId, review) =>
    axios.post(
      `${base(accountId)}/qualifications/${recordIdentity(qualificationId)}/ending_attempts/${recordIdentity(attemptId)}/reprocess`,
      review
    ),
  queueCalendars: (accountId, unitId, calendarId, params = {}) =>
    axios.get(`${base(accountId)}/queue_calendars`, {
      params: {
        ...params,
        unit_id: recordIdentity(unitId),
        calendar_id: calendarIdentity(calendarId),
      },
    }),
  queueCalendar: (accountId, unitId, queueId) =>
    axios.get(`${base(accountId)}/queue_calendars/${recordIdentity(queueId)}`, {
      params: { unit_id: recordIdentity(unitId) },
    }),
  saveQueueCalendar: (accountId, queueId, body) =>
    axios.patch(
      `${base(accountId)}/queue_calendars/${recordIdentity(queueId)}`,
      body
    ),
  removeQueueCalendar: (accountId, queueId, body) =>
    axios.delete(
      `${base(accountId)}/queue_calendars/${recordIdentity(queueId)}`,
      { data: body }
    ),
  unitCalendars: (accountId, unitId, params = {}) =>
    axios.get(`${base(accountId)}/unit_calendars`, {
      params: { ...params, unit_id: recordIdentity(unitId) },
    }),
  unitCalendar: (accountId, unitId, id) =>
    axios.get(`${base(accountId)}/unit_calendars/${calendarIdentity(id)}`, {
      params: { unit_id: recordIdentity(unitId) },
    }),
  calendarIvrUsages: (accountId, unitId, id, params = {}) =>
    axios.get(
      `${base(accountId)}/unit_calendars/${calendarIdentity(id)}/ivr_usages`,
      {
        params: { ...params, unit_id: recordIdentity(unitId) },
      }
    ),
  saveUnitCalendar: (
    accountId,
    unitId,
    calendar,
    revision,
    existing = false
  ) => {
    const path = `${base(accountId)}/unit_calendars`;
    const id = calendarIdentity(calendar.id);
    const data = {
      unit_id: recordIdentity(unitId),
      calendar,
      expected_revision: revision,
    };
    return existing
      ? axios.patch(`${path}/${id}`, data)
      : axios.post(path, data);
  },
  previewUnitCalendar: (accountId, unitId, id, date) =>
    axios.get(
      `${base(accountId)}/unit_calendars/${calendarIdentity(id)}/preview`,
      { params: { unit_id: recordIdentity(unitId), date } }
    ),
  teamSupervisionCandidates: (accountId, teamId, params = {}) =>
    axios.get(
      `${base(accountId)}/team_supervisions/${recordIdentity(teamId)}/candidates`,
      { params }
    ),
  saveTeamSupervision: (accountId, teamId, supervision, options = {}) =>
    axios.patch(
      `${base(accountId)}/team_supervisions/${recordIdentity(teamId)}`,
      { supervision, expected_revision: options.expected_revision }
    ),
  moveAudioAssets: (accountId, body) =>
    axios.post(`${base(accountId)}/audio_asset_moves`, body),
  audioArchive: (accountId, items) =>
    axios.post(
      `${base(accountId)}/audio_archives`,
      { items },
      { responseType: 'blob', timeout: 30000 }
    ),
  audioBytes: (accountId, assetId, versionId) =>
    axios.get(
      `${base(accountId)}/audio_assets/${recordIdentity(assetId)}/versions/${recordIdentity(versionId)}/bytes`,
      { responseType: 'blob', timeout: 30000 }
    ),
  audioInspections: (accountId, assetId, versionId, params = {}) =>
    axios.get(audioInspectionPath(accountId, assetId, versionId), { params }),
  inspectAudioVersion: (accountId, assetId, versionId, idempotencyKey) =>
    axios.post(audioInspectionPath(accountId, assetId, versionId), {
      idempotency_key: idempotencyKey,
    }),
  audioAssets: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/audio_assets`, { params }),
  audioAsset: (accountId, id) =>
    axios.get(`${base(accountId)}/audio_assets/${recordIdentity(id)}`),
  audioQueueUsages: (accountId, id, params = {}) =>
    axios.get(
      `${base(accountId)}/audio_assets/${recordIdentity(id)}/queue_usages`,
      { params }
    ),
  queueAudioBinding: (accountId, id, unitId) =>
    axios.get(`${base(accountId)}/queue_audio_bindings/${recordIdentity(id)}`, {
      params: { unit_id: recordIdentity(unitId) },
    }),
  saveQueueAudioBinding: (accountId, id, unitId, binding) =>
    axios.patch(
      `${base(accountId)}/queue_audio_bindings/${recordIdentity(id)}`,
      { binding },
      { params: { unit_id: recordIdentity(unitId) } }
    ),
  audioUsages: (accountId, id, params = {}) =>
    axios.get(`${base(accountId)}/audio_assets/${recordIdentity(id)}/usages`, {
      params,
    }),
  duplicateAudioAsset: (accountId, id, body) =>
    axios.post(
      `${base(accountId)}/audio_assets/${recordIdentity(id)}/duplicate`,
      body
    ),
  retireAudioAssets: (accountId, body) =>
    axios.post(`${base(accountId)}/audio_catalog_retirements`, body),
  retireAudioAsset: (accountId, id, body) =>
    axios.post(
      `${base(accountId)}/audio_assets/${recordIdentity(id)}/catalog_retirement`,
      body
    ),
  receiveAudioAsset: (accountId, body) =>
    axios.post(`${base(accountId)}/audio_assets`, body),
  updateAudioAsset: (accountId, id, asset, options = {}) =>
    axios.patch(`${base(accountId)}/audio_assets/${recordIdentity(id)}`, {
      asset,
      ...options,
    }),
  audioVersions: (accountId, id, params = {}) =>
    axios.get(
      `${base(accountId)}/audio_assets/${recordIdentity(id)}/versions`,
      {
        params,
      }
    ),
  audioVersion: (accountId, assetId, versionId) =>
    axios.get(
      `${base(accountId)}/audio_assets/${recordIdentity(assetId)}/versions/${recordIdentity(versionId)}`
    ),
  receiveAudioVersion: (accountId, id, body) =>
    axios.post(
      `${base(accountId)}/audio_assets/${recordIdentity(id)}/versions`,
      body
    ),
  audioFolders: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/audio_folders`, { params }),
  audioFolder: (accountId, id) =>
    axios.get(`${base(accountId)}/audio_folders/${recordIdentity(id)}`),
  saveAudioFolder: (accountId, id, folder, options = {}) =>
    id !== undefined && id !== null
      ? axios.patch(`${base(accountId)}/audio_folders/${recordIdentity(id)}`, {
          folder,
          ...options,
        })
      : axios.post(`${base(accountId)}/audio_folders`, { folder }),
  acwForms: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/acw_forms`, { params }),
  saveAcwForm: (accountId, id, form) =>
    id
      ? axios.patch(`${base(accountId)}/acw_forms/${recordIdentity(id)}`, {
          acw_form: form,
        })
      : axios.post(`${base(accountId)}/acw_forms`, { acw_form: form }),
  acwFormHistory: (accountId, id, page = 1) =>
    axios.get(`${base(accountId)}/acw_forms/${recordIdentity(id)}/versions`, {
      params: { page },
    }),
  acwFormVersion: (accountId, id, revision) =>
    axios.get(
      `${base(accountId)}/acw_forms/${recordIdentity(id)}/versions/${ivrRevision(revision)}`
    ),
  ivrReference: (accountId, resource, id) => {
    if (!['units', 'queues'].includes(resource))
      throw new Error('Invalid IVR reference type');
    return axios.get(`${base(accountId)}/${resource}/${recordIdentity(id)}`);
  },
  ivrDrafts: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/ivr_drafts`, { params }),
  saveIvrDraft: (accountId, id, draft) =>
    id
      ? axios.patch(ivrPath(accountId, id), { ivr_draft: draft })
      : axios.post(`${base(accountId)}/ivr_drafts`, { ivr_draft: draft }),
  restoreLocalIvrVersion: (accountId, id, restoration) =>
    axios.post(`${ivrPath(accountId, id)}/local_restoration`, {
      local_restoration: restoration,
    }),
  ivrHistory: (accountId, id, page = 1) =>
    axios.get(`${ivrPath(accountId, id)}/versions`, { params: { page } }),
  ivrVersion: (accountId, id, revision) =>
    axios.get(`${ivrPath(accountId, id)}/versions/${ivrRevision(revision)}`),
  exportIvrDraft: (accountId, id, revision) =>
    axios.get(`${ivrPath(accountId, id)}/export`, {
      params: { revision: ivrRevision(revision) },
      responseType: 'blob',
    }),
  previewIvrDraft: (accountId, preview) =>
    axios.post(`${base(accountId)}/ivr_drafts/preview`, {
      ivr_preview: preview,
    }),
  brdPlan: (accountId, id, revision, inventory = false, dtmf = null) =>
    axios.post(`${ivrPath(accountId, id)}/brd_plan`, {
      revision: ivrRevision(revision),
      inventory,
      ...(dtmf === null ? {} : { dtmf }),
    }),
  simulateIvrDraft: (accountId, id, revision, dtmf) =>
    axios.post(`${ivrPath(accountId, id)}/simulate`, {
      ivr_simulation: { revision: ivrRevision(revision), dtmf },
    }),
  configurationRecord: (accountId, resource, id) => {
    const paths = {
      units: 'units',
      queues: 'queues',
      memberships: 'queue_memberships',
      access_users: 'access_authorizations/users',
      access_teams: 'access_authorizations/teams',
      team_supervisions: 'team_supervisions',
      ivr_drafts: 'ivr_drafts',
      acw_forms: 'acw_forms',
      routing_rules: 'routing_rules',
      audio_folders: 'audio_folders',
      audio_assets: 'audio_assets',
    };
    if (!paths[resource] || !/^[1-9]\d*$/.test(String(id)))
      throw new Error('Invalid configuration context');
    if (resource === 'ivr_drafts') return axios.get(ivrPath(accountId, id));
    if (resource === 'team_supervisions')
      return axios.get(
        `${base(accountId)}/team_supervisions/${recordIdentity(id)}`
      );
    if (resource === 'audio_folders')
      return axios.get(
        `${base(accountId)}/audio_folders/${recordIdentity(id)}`
      );
    if (resource === 'audio_assets')
      return axios.get(`${base(accountId)}/audio_assets/${recordIdentity(id)}`);
    if (resource === 'acw_forms')
      return axios.get(`${base(accountId)}/acw_forms/${recordIdentity(id)}`);
    if (resource === 'routing_rules')
      return axios.get(
        `${base(accountId)}/routing_rules/${recordIdentity(id)}`
      );
    return axios.get(`${base(accountId)}/${paths[resource]}/${Number(id)}`);
  },
  pauseCatalog: accountId => axios.get(`${base(accountId)}/pause_catalog`),
  requestDeferredPause: (accountId, values, approvalDigest) =>
    axios.post(`${base(accountId)}/deferred_pause_request`, {
      deferred_pause_request: values,
      ...(approvalDigest ? { expected_approval_digest: approvalDigest } : {}),
    }),
  previewPauseApproval: (accountId, values) =>
    axios.post(`${base(accountId)}/deferred_pause_request/preview`, {
      deferred_pause_request: values,
    }),
  applyApprovedPause: (accountId, requestId, stateVersion) =>
    axios.post(`${base(accountId)}/deferred_pause_request/apply`, {
      deferred_pause_request: {
        request_id: requestId,
        expected_state_version: stateVersion,
      },
    }),
  cancelDeferredPause: (accountId, requestId) =>
    axios.delete(`${base(accountId)}/deferred_pause_request`, {
      data: { request_id: requestId },
    }),
  updatePauseCatalog: (accountId, catalog, options = {}) =>
    axios.patch(`${base(accountId)}/pause_catalog`, {
      ...options,
      pause_catalog: catalog,
    }),
  agentProfiles: (accountId, unitId) =>
    axios.get(base(accountId) + '/agent_profiles', {
      params: { unit_id: unitId },
    }),
  saveAgentProfile: (accountId, unitId, profile, id, revision) => {
    const path = base(accountId) + '/agent_profiles';
    const body = {
      unit_id: unitId,
      agent_profile: profile,
      expected_revision: revision,
    };
    return id ? axios.patch(path + '/' + id, body) : axios.post(path, body);
  },
  administration: accountId => axios.get(`${base(accountId)}/administration`),
  pabxCatalog: (accountId, resource, signal) =>
    axios.get(
      `${base(accountId)}/pabx_catalog/${encodeURIComponent(resource)}`,
      {
        signal,
        timeout: 60000,
      }
    ),
  extensionAccess: (accountId, data) =>
    axios.post(`${base(accountId)}/pabx_publications/extensions/access`, data),
  publicationOptions: (accountId, resource, params, signal) =>
    axios.get(
      `${base(accountId)}/pabx_publications/${encodeURIComponent(resource)}`,
      { params: catalogParams(resource, params), signal, timeout: 60000 }
    ),
  pabxPublication: (accountId, resource, action, data) => {
    if (!['review', 'publish', 'check'].includes(action))
      throw new Error('Invalid action');
    return axios.post(
      `${base(accountId)}/pabx_publications/${encodeURIComponent(resource)}/${action}`,
      data,
      { timeout: 90000 }
    );
  },
  pabxEntries: (accountId, resource, params, signal) =>
    axios.get(
      `${base(accountId)}/pabx_catalog/${encodeURIComponent(resource)}/${params.page ? 'review' : 'local'}`,
      {
        params: catalogParams(resource, params),
        signal,
        timeout: 60000,
      }
    ),
  syncPabxEntries: (accountId, resource, attributes) =>
    axios.post(
      `${base(accountId)}/pabx_catalog/${encodeURIComponent(resource)}/sync`,
      attributes,
      { timeout: 60000 }
    ),
  importPabxQueue: (accountId, attributes) =>
    axios.post(`${base(accountId)}/pabx_catalog/queues`, attributes, {
      timeout: 60000,
    }),
  accessAuthorizations: (accountId, type, params = {}) => {
    if (!['users', 'teams'].includes(type))
      throw new Error('Invalid authority context');
    return axios.get(`${base(accountId)}/access_authorizations/${type}`, {
      params,
    });
  },
  saveAccessAuthorization: (accountId, type, id, authorization, options) => {
    if (!['users', 'teams'].includes(type))
      throw new Error('Invalid authority context');
    const { managerConfirmation, ...revision } = options || {};
    return axios.patch(
      `${base(accountId)}/access_authorizations/${type}/${recordIdentity(id)}`,
      {
        ...revision,
        authorization,
        ...(managerConfirmation
          ? { manager_confirmation: managerConfirmation }
          : {}),
      }
    );
  },
  administrativeList: (accountId, section, params = {}) =>
    axios.get(
      `${base(accountId)}/administration/${encodeURIComponent(section)}`,
      { params }
    ),
  configurationAudits: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/configuration_audits`, { params }),
  configurationAudit: (accountId, id, config = {}) =>
    axios.get(`${base(accountId)}/configuration_audits/${Number(id)}`, config),
  configurationReview: (accountId, id, config = {}) =>
    axios.get(
      `${base(accountId)}/configuration_audits/${Number(id)}/configuration_review`,
      config
    ),
  prepareConfigurationReview: (accountId, id, input, config = {}) =>
    axios.post(
      `${base(accountId)}/configuration_audits/${Number(id)}/configuration_review`,
      { configuration_review: input },
      config
    ),
  exportConfigurationAudits: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/configuration_audits/export`, {
      params,
      responseType: 'blob',
    }),
  acwPolicy: accountId => axios.get(`${base(accountId)}/acw_policy`),
  endingRules: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/acw_policy/ending_rules`, { params }),
  endingRuleSourceContext: (accountId, queueId) =>
    axios.get(`${base(accountId)}/acw_policy/ending_rules/source_context`, {
      params: { queue_id: recordIdentity(queueId) },
    }),
  activateEndingRule: (accountId, ruleCode, expectedRevision, requestKey) =>
    axios.post(`${base(accountId)}/acw_policy/ending_rules/activate`, {
      rule_code: ruleCode,
      expected_revision: expectedRevision,
      request_key: requestKey,
    }),
  endingRuleReadiness: (accountId, ruleCode, expectedRevision) =>
    axios.get(`${base(accountId)}/acw_policy/ending_rules/readiness`, {
      params: { rule_code: ruleCode, expected_revision: expectedRevision },
    }),
  saveEndingRule: (accountId, rule, expectedRevision) =>
    axios.post(`${base(accountId)}/acw_policy/ending_rules`, {
      private_rule: rule,
      expected_revision: expectedRevision,
    }),
  updateAcwPolicy: (accountId, limits, options = {}) =>
    axios.patch(`${base(accountId)}/acw_policy`, { ...options, limits }),
  qualifications: (accountId, params) =>
    axios.get(`${base(accountId)}/qualifications`, { params }),
  qualificationFormContext: (accountId, id, reasonCode) =>
    axios.get(
      `${base(accountId)}/qualifications/${recordIdentity(id)}/form_context`,
      { params: { reason_code: reasonCode } }
    ),
  startQualification: (accountId, params) =>
    axios.post(`${base(accountId)}/qualifications`, params),
  confirmQualificationReason: (accountId, id, body) =>
    axios.post(
      `${base(accountId)}/qualifications/${recordIdentity(id)}/confirm_reason`,
      body
    ),
  saveQualificationDraft: (accountId, id, qualification, expectedRevision) =>
    axios.patch(
      `${base(accountId)}/qualifications/${recordIdentity(id)}/draft`,
      {
        qualification,
        expected_draft_revision: expectedRevision,
      }
    ),
  completeQualification: (accountId, id, qualification, options = {}) =>
    axios.patch(`${base(accountId)}/qualifications/${recordIdentity(id)}`, {
      ...options,
      qualification,
    }),
  agentState: accountId => axios.get(`${base(accountId)}/agent_state`),
  agentStateHistory: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/agent_state_histories`, { params }),
  updateAgentState: (accountId, agentState) =>
    axios.patch(`${base(accountId)}/agent_state`, { agent_state: agentState }),
  supervisor: accountId => axios.get(`${base(accountId)}/supervisor`),
  pabxMonitor: (accountId, signal) =>
    axios.get(`${base(accountId)}/pabx_monitor`, { signal, timeout: 30000 }),
  extensions: (accountId, signal) =>
    axios.get(`${base(accountId)}/supervisor/extensions`, { signal }),
  extensionHistory: (accountId, memberId, params) =>
    axios.get(
      `${base(accountId)}/supervisor/extensions/${encodeURIComponent(memberId)}/history`,
      { params }
    ),
  operationalHealth: accountId =>
    axios.get(`${base(accountId)}/integrations/health`),
  commands: accountId => axios.get(`${base(accountId)}/commands`),
  createCommand: (accountId, command) =>
    axios.post(`${base(accountId)}/commands`, { command }),
  events: accountId => axios.get(`${base(accountId)}/events`),
  reprocessEvent: (accountId, id) =>
    axios.post(`${base(accountId)}/events/${Number(id)}/reprocess`),
  context: accountId =>
    axios.get(`${base(accountId)}/context`, { timeout: 30000 }),
  customerContext: (accountId, phone) =>
    axios.get(`${base(accountId)}/customer_context`, { params: { phone } }),
  units: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/units`, { params }),
  saveUnit: (accountId, unit, id, options = {}) =>
    id
      ? axios.patch(`${base(accountId)}/units/${Number(id)}`, {
          ...options,
          unit,
        })
      : axios.post(`${base(accountId)}/units`, { unit }),
  queues: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/queues`, { params }),
  queueMemberships: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/queue_memberships`, { params }),
  saveQueueMembership: (accountId, queueMembership, id, options = {}) =>
    id
      ? axios.patch(`${base(accountId)}/queue_memberships/${Number(id)}`, {
          ...options,
          queue_membership: queueMembership,
        })
      : axios.post(`${base(accountId)}/queue_memberships`, {
          queue_membership: queueMembership,
        }),
  saveQueue: (accountId, queue, id, options = {}) =>
    id
      ? axios.patch(`${base(accountId)}/queues/${Number(id)}`, {
          ...options,
          queue,
        })
      : axios.post(`${base(accountId)}/queues`, { queue }),
  calls: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/call_sessions`, { params, timeout: 30000 }),
  call: (accountId, id) =>
    axios.get(`${base(accountId)}/call_sessions/${recordIdentity(id)}`),
  saveCallObservations: (accountId, id, observations) =>
    axios.patch(`${base(accountId)}/call_sessions/${Number(id)}/observations`, {
      observations,
    }),
  callObservations: (accountId, id, params = {}) =>
    axios.get(`${base(accountId)}/call_sessions/${Number(id)}/observations`, {
      params,
    }),
  cases: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/cases`, { params }),
  case: (accountId, id) => axios.get(`${base(accountId)}/cases/${Number(id)}`),
  createCase: (accountId, record) =>
    axios.post(`${base(accountId)}/cases`, { case: record }),
  updateCase: (accountId, id, record) =>
    axios.patch(`${base(accountId)}/cases/${Number(id)}`, { case: record }),
  callbacks: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/callbacks`, { params }),
  createCallback: (accountId, callback) =>
    axios.post(`${base(accountId)}/callbacks`, { callback }),
  updateCallback: (accountId, id, callback) =>
    axios.patch(`${base(accountId)}/callbacks/${Number(id)}`, { callback }),
  routingRules: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/routing_rules`, { params }),
  saveRoutingRule: (accountId, routingRule, id, options = {}) =>
    id
      ? axios.patch(`${base(accountId)}/routing_rules/${recordIdentity(id)}`, {
          ...options,
          routing_rule: routingRule,
        })
      : axios.post(`${base(accountId)}/routing_rules`, {
          routing_rule: routingRule,
        }),
  exportRecordingsReport: (accountId, params, signal) =>
    axios.get(`${base(accountId)}/reports/recordings/export`, {
      params,
      signal,
      responseType: 'blob',
    }),
  recordingQualityReport: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/recordings/quality_report`, {
      params,
      timeout: 40000,
    }),
  recordings: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/recordings`, { params }),
  recordingArchive: (accountId, items, options = {}) =>
    axios.post(
      `${base(accountId)}/recording_archives`,
      { items },
      {
        ...options,
        responseType: 'blob',
      }
    ),
  recordingAttendants: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/recordings/attendants`, { params }),
  recording: (accountId, id) =>
    axios.get(`${base(accountId)}/recordings/${id}`),
  recordingBytes: (accountId, id, action, signal) =>
    axios.get(`${base(accountId)}/recordings/${id}/${action}`, {
      responseType: 'blob',
      signal,
    }),
  recordingAccessHistory: (accountId, id, params = {}) =>
    axios.get(
      `${base(accountId)}/recordings/${recordIdentity(id)}/access_history`,
      { params }
    ),
  recordingReproduction: (accountId, id, data) =>
    axios.post(`${base(accountId)}/recordings/${id}/reproduce`, data),
  qualityReview: (accountId, id) =>
    axios.get(
      `${base(accountId)}/recordings/${recordIdentity(id)}/quality_review`,
      { timeout: 30000 }
    ),
  recordingTranscript: (accountId, id) =>
    axios.get(
      `${base(accountId)}/recordings/${recordIdentity(id)}/quality_review/transcript`,
      { timeout: 30000 }
    ),
  saveQualityReview: (accountId, id, values) =>
    axios.post(
      `${base(accountId)}/recordings/${recordIdentity(id)}/quality_review`,
      { quality_review: values },
      { timeout: 30000 }
    ),
  recordingEndingContext: (accountId, id, page = 1) =>
    axios.get(
      `${base(accountId)}/recordings/${recordIdentity(id)}/ending_context`,
      { params: { page } }
    ),
  qualityReviewHistory: (accountId, id, params = {}) =>
    axios.get(
      `${base(accountId)}/recordings/${recordIdentity(id)}/quality_review/history`,
      { params }
    ),
  reportSummary: (accountId, params = {}) =>
    axios.get(`${base(accountId)}/reports/summary`, { params }),
  integrationCapabilities: accountId =>
    axios.get(`${base(accountId)}/integrations/capabilities`),
};
