const kinds = new Map([
  ['unit_configuration', 'JrcContactCenter::Unit'],
  ['queue_configuration', 'JrcContactCenter::Queue'],
]);
export const requiresConfigurationOrigin = request =>
  request?.module_key === 'contact_center' && kinds.has(request.event_key);
export const validConfigurationOrigin = request => {
  const origin = request?.origin;
  return (
    requiresConfigurationOrigin(request) &&
    kinds.get(request.event_key) === request.resource_type &&
    origin?.kind === 'contact_center_configuration' &&
    origin.local_only === true &&
    origin.provider_confirmed === false &&
    Number.isSafeInteger(origin.audit_event_id) &&
    origin.audit_event_id > 0 &&
    /^[a-f0-9]{64}$/.test(origin.configuration_revision || '') &&
    /^[a-f0-9]{64}$/.test(origin.audit_sha256 || '')
  );
};
