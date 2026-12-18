// Native routes only. This link grants no source access; the destination API reauthorizes the record.
const routes = new Map([
  [
    'JrcContactCenter::Unit',
    ['jrc_contact_center_admin_section', 'unit', 'audit'],
  ],
  [
    'JrcContactCenter::Queue',
    ['jrc_contact_center_admin_section', 'queue', 'audit'],
  ],
  ['JrcCrm::Deal', ['crm_deals', 'dealId']],
  [
    'JrcCrm::BackofficeRequest',
    ['crm_backoffice_request', 'requestId', 'parameter'],
  ],
  ['JrcCrm::Proposal', ['crm_proposals', 'proposalId']],
  ['JrcCrm::SalesOrder', ['crm_orders', 'orderId']],
  ['JrcCrm::Contract', ['crm_contracts', 'contractId']],
]);
const id = value => {
  if (!['number', 'string'].includes(typeof value)) return null;
  const text = String(value);
  return /^[1-9]\d*$/.test(text) && Number.isSafeInteger(Number(text))
    ? text
    : null;
};
export const approvalOriginRoute = (accountId, request) => {
  const account = id(accountId);
  const resource = id(request?.resource_id);
  const route = routes.get(request?.resource_type);
  if (!account || !resource || !route) return null;
  if (request.account_id !== undefined && id(request.account_id) !== account)
    return null;
  const destination = { name: route[0], params: { accountId: account } };
  if (route[2] === 'audit') {
    if (
      request.module_key !== 'contact_center' ||
      request.event_key !== `${route[1]}_configuration` ||
      request.origin?.kind !== 'contact_center_configuration'
    )
      return null;
    destination.params.section = 'audit';
    destination.query = {
      audit_config_resource_type: route[1],
      audit_config_resource_id: resource,
      audit_config_history: 'true',
    };
    return destination;
  }
  if (route[2] === 'parameter') destination.params[route[1]] = resource;
  else destination.query = { [route[1]]: resource };
  return destination;
};
