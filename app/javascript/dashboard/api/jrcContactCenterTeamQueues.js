/* global axios */

const identity = value => {
  const id = String(value);
  if (
    (typeof value === 'number' && !Number.isSafeInteger(value)) ||
    !/^[1-9][0-9]{0,18}$/.test(id) ||
    (id.length === 19 && id > '9223372036854775807')
  )
    throw new Error('Invalid team queue context');
  return id;
};
const path = (accountId, teamId) =>
  `/api/v1/accounts/${identity(accountId)}/jrc_contact_center/team_queue_links/${identity(teamId)}`;

export default {
  show: (accountId, teamId) =>
    axios.get(path(accountId, teamId), { timeout: 20000 }),
  candidates: (accountId, teamId, params) =>
    axios.get(`${path(accountId, teamId)}/candidates`, {
      params,
      timeout: 20000,
    }),
  update: (accountId, teamId, queueIds, revision) =>
    axios.patch(
      path(accountId, teamId),
      { queue_ids: queueIds, expected_revision: revision },
      { timeout: 20000 }
    ),
};
