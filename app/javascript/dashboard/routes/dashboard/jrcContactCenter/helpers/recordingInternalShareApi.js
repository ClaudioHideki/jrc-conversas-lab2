/* global axios */

export const nativeRecordingId = value => {
  const id = String(value);
  if (
    (typeof value !== 'string' && typeof value !== 'number') ||
    (typeof value === 'number' && !Number.isSafeInteger(value)) ||
    !/^[1-9][0-9]{0,18}$/.test(id) ||
    (id.length === 19 && id > '9223372036854775807')
  )
    throw new TypeError('Invalid native recording link identity');
  return id;
};

export const recordingLinkTarget = query => {
  if (query.recording_id === undefined && query.call_session_id === undefined)
    return null;
  if (
    typeof query.recording_id !== 'string' ||
    typeof query.call_session_id !== 'string'
  )
    throw new TypeError('Invalid native recording link');
  return {
    id: nativeRecordingId(query.recording_id),
    call_session_id: nativeRecordingId(query.call_session_id),
  };
};

export const recordingInternalPath = (accountId, recordingId, callSessionId) =>
  `/app/accounts/${nativeRecordingId(accountId)}/contact-center/gravacoes?recording_id=${nativeRecordingId(recordingId)}&call_session_id=${nativeRecordingId(callSessionId)}`;

export const validInternalShare = (
  body,
  accountId,
  recordingId,
  callSessionId,
  requestId
) => {
  try {
    return (
      body?.contract_version === 1 &&
      body.account_id === nativeRecordingId(accountId) &&
      body.recording_id === nativeRecordingId(recordingId) &&
      body.call_session_id === nativeRecordingId(callSessionId) &&
      body.request_id === requestId &&
      body.audit_id === nativeRecordingId(body.audit_id) &&
      body.path === recordingInternalPath(accountId, recordingId, callSessionId)
    );
  } catch {
    return false;
  }
};

export default {
  readLink(accountId, recordingId, callSessionId) {
    return axios.get(
      `/api/v1/accounts/${nativeRecordingId(accountId)}/jrc_contact_center/recordings/${nativeRecordingId(recordingId)}`,
      {
        params: { call_session_id: nativeRecordingId(callSessionId) },
        timeout: 20000,
      }
    );
  },
  prepare(accountId, recordingId, callSessionId, requestId) {
    return axios.post(
      `/api/v1/accounts/${nativeRecordingId(accountId)}/jrc_contact_center/recordings/${nativeRecordingId(recordingId)}/internal_share`,
      {
        call_session_id: nativeRecordingId(callSessionId),
        request_id: requestId,
      },
      { timeout: 20000 }
    );
  },
};
