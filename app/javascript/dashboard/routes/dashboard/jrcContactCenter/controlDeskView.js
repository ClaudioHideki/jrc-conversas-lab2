import { inject } from 'vue';

// Only presentation follows the entry point. Route guards and API capabilities
// continue to determine access independently of the requested layout.
export const isControlDeskView = route =>
  [
    'jrc_contact_center_control_desk',
    'jrc_contact_center_admin_section',
  ].includes(route?.name) ||
  (route?.query?.from_control_desk === '1' &&
    [
      'jrc_contact_center_recordings',
      'jrc_contact_center_pabx_configuration',
      'jrc_contact_center_ivr',
      'jrc_contact_center_settings',
    ].includes(route.name));

export const deskQuery = route =>
  isControlDeskView(route)
    ? { ...route.query, from_control_desk: '1' }
    : route.query;

// Queue linking also supports users with delegated PABX desk access.
// The catalog API checks the account, unit and operation on every request.
export const showCatalogSync = (context, resource) => {
  const access = context?.capabilities;
  if (!access?.configuration_global) return false;
  if (resource === 'queues') {
    return (
      access.administer === true ||
      context.cards?.some(card => card.key === 'pabx') === true
    );
  }
  return (
    ['numbers', 'extensions', 'ivr', 'audio', 'hours'].includes(resource) &&
    access.administer === true
  );
};

// Dialogs may be teleported outside the desk, but retain their Vue parent.
export const useControlDeskView = () => inject('controlDeskView', false);
