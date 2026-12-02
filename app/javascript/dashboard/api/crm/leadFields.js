/* global axios */
import ApiClient from '../ApiClient';

const api = new ApiClient('crm/lead_fields', { accountScoped: true });

export default {
  get: async accountId => axios.get(api.urlForAccount(accountId)),
  update: (accountId, fields) =>
    axios.patch(api.urlForAccount(accountId), { fields }),
};
