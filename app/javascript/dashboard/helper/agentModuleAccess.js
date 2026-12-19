const sidebar = {
  Inbox: 'attendance',
  Conversation: 'attendance',
  'JRC Email Center': 'attendance',
  'JRC Calls Center': 'pabx',
  'JRC Call Center': 'call_center',
  'WhatsApp Calling': 'pabx',
  Customers: 'customers',
  Companies: 'customers',
  Contacts: 'contacts',
  CRM: 'crm',
  Backoffice: 'crm',
  Sales: 'sales',
  Relationship: 'relationship',
  'JRC Campaigns': 'campaigns',
  'JRC Projects': 'projects',
  'JRC Service Desk': 'service_desk',
  'JRC Service Desk Structure': 'service_desk',
  'JRC Approvals': 'approvals',
  Reports: 'reports',
  Settings: 'settings',
  'JRC Flows': 'flows',
  Captain: 'ai',
  'JRC AI Agents': 'ai',
  'JRC AI Insights': 'ai',
  'JRC AI Administration': 'ai',
  'Video Conference': 'meetings',
  'Help Center': 'knowledge',
};
const routes = {
  conversations: 'attendance',
  inbox: 'attendance',
  'central-atendimento': 'attendance',
  emails: 'attendance',
  chamadas: 'pabx',
  contacts: 'contacts',
  customers: 'customers',
  clientes: 'customers',
  companies: 'customers',
  crm: 'crm',
  backoffice: 'crm',
  sales: 'sales',
  'service-desk': 'service_desk',
  'service-desk-structure': 'service_desk',
  'service-desk-access': 'service_desk',
  projetos: 'projects',
  projects: 'projects',
  'contact-center': 'call_center',
  reports: 'reports',
  approvals: 'approvals',
  settings: 'settings',
  relationship: 'relationship',
  relacionamento: 'relationship',
  'help-center': 'knowledge',
  portals: 'knowledge',
  campaigns: 'campaigns',
  campanhas: 'campaigns',
  meetings: 'meetings',
  flows: 'flows',
};
export const sidebarModule = name => sidebar[name];
export const routeModule = path =>
  routes[path?.match(/\/accounts\/\d+\/([^/?#]+)/)?.[1]];
export const agentModuleBlocked = (member, key) =>
  Boolean(
    key &&
      member?.role === 'agent' &&
      String(member.id) === '1' &&
      member.module_denied?.includes(key + '.view')
  );
