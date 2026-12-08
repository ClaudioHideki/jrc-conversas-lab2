/* global axios */
import { canonicalId } from '../routes/dashboard/serviceDesk/helpers/access';
const base = account => {
  const id = canonicalId(account);
  if (!id) throw new TypeError('Invalid account');
  return `/api/v1/accounts/${id}/jrc_service_desk/satisfaction_reports`;
};
const automatic = (account, unit) => {
  const accountId = canonicalId(account);
  const unitId = canonicalId(unit);
  if (!accountId || !unitId) throw new TypeError('Invalid survey scope');
  return `/api/v1/accounts/${accountId}/jrc_service_desk/automatic_surveys/${unitId}`;
};
const routeId = value => {
  const id = canonicalId(value);
  if (!id) throw new TypeError('Invalid identifier');
  return id;
};
export default {
  automaticSettings: (account, unit, signal) =>
    axios
      .get(automatic(account, unit), { signal })
      .then(response => response.data),
  saveAutomatic: (account, unit, values, signal) =>
    axios
      .patch(automatic(account, unit), values, { signal })
      .then(response => response.data),
  companyPolicy: (account, unit, company, signal) =>
    axios
      .get(`${automatic(account, unit)}/company_policy/${routeId(company)}`, {
        signal,
      })
      .then(response => response.data),
  saveCompanyPolicy: (account, unit, company, values, signal) =>
    axios.patch(
      `${automatic(account, unit)}/company_policy/${routeId(company)}`,
      values,
      { signal }
    ),
  automaticLinks: (account, unit, ticket, signal) =>
    axios
      .get(`${automatic(account, unit)}/links`, {
        signal,
        params: { ticket_id: ticket },
      })
      .then(response => response.data),
  revokeAutomaticLink: (account, unit, survey, signal) =>
    axios.delete(`${automatic(account, unit)}/links/${routeId(survey)}`, {
      signal,
    }),
  retryAutomaticLink: (account, unit, survey, signal) =>
    axios.post(
      `${automatic(account, unit)}/links/${routeId(survey)}/retry`,
      {},
      { signal }
    ),
  report: (account, params, signal) =>
    axios
      .get(base(account), { params, signal, timeout: 20000 })
      .then(response => response.data),
  export: (account, params, signal) =>
    axios
      .get(`${base(account)}/export`, {
        params,
        signal,
        timeout: 60000,
        responseType: 'blob',
      })
      .then(response => {
        if (!String(response.headers['content-type']).startsWith('text/csv'))
          throw new TypeError('Invalid survey file');
        return response.data;
      }),
};
