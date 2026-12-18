import jrcMigrations from './jrcMigrations.json';
import jrcOperator from './jrcOperator.json';
import jrcApprovals from './jrcApprovals.json';
import jrcHome from './jrcHome.json';
import jrcBroker from './jrcBroker.json';
import calls from './calls.json';
import voiceV4 from './voiceV4.json';
// This existing catalogue already contains the Portuguese operational labels.
// Register it explicitly instead of depending on the English fallback locale.
import jrcContactCenter from '../en/jrcContactCenter.json';
import jrcContactCenterAudioQueues from './jrcContactCenterAudioQueues.json';
import jrcContactCenterSynthesis from './jrcContactCenterSynthesis.json';
import jrcContactCenterSpeech from './jrcContactCenterSpeech.json';
import jrcContactCenterNavigation from './jrcContactCenter.json';
import jrcNico from './jrcNico.json';
import jrcNicoHelpdesk from './jrcNicoHelpdesk.json';
import crm from './crm.json';
import jrcServiceDesk from './jrcServiceDesk.json';
import advancedFilters from './advancedFilters.json';
import agentBots from './agentBots.json';
import agentMgmt from './agentMgmt.json';
import attributesMgmt from './attributesMgmt.json';
import auditLogs from './auditLogs.json';
import automation from './automation.json';
import bulkActions from './bulkActions.json';
import campaign from './campaign.json';
import cannedMgmt from './cannedMgmt.json';
import chatlist from './chatlist.json';
import companies from './companies.json';
import components from './components.json';
import contact from './contact.json';
import contactFilters from './contactFilters.json';
import contentTemplates from './contentTemplates.json';
import conversation from './conversation.json';
import csatMgmt from './csatMgmt.json';
import customRole from './customRole.json';
import datePicker from './datePicker.json';
import emoji from './emoji.json';
import general from './general.json';
import generalSettings from './generalSettings.json';
import helpCenter from './helpCenter.json';
import inbox from './inbox.json';
import inboxMgmt from './inboxMgmt.json';
import integrationApps from './integrationApps.json';
import integrations from './integrations.json';
import labelsMgmt from './labelsMgmt.json';
import login from './login.json';
import macros from './macros.json';
import mfa from './mfa.json';
import onboarding from './onboarding.json';
import report from './report.json';
import resetPassword from './resetPassword.json';
import search from './search.json';
import setNewPassword from './setNewPassword.json';
import sessionLimit from './sessionLimit.json';
import settings from './settings.json';
import signup from './signup.json';
import sla from './sla.json';
import snooze from './snooze.json';
import teamsSettings from './teamsSettings.json';
import webhooks from './webhooks.json';
import whatsappTemplates from './whatsappTemplates.json';
import whatsappCalling from './whatsappCalling.json';
import yearInReview from './yearInReview.json';

import relationshipSurveyModels from './relationshipSurveyModels.json';

const localizedContactCenter = {
  ...jrcContactCenter,
  ...jrcContactCenterAudioQueues,
  ...jrcContactCenterSynthesis,
  ...jrcContactCenterSpeech,
  JRC_CONTACT_CENTER: {
    ...jrcContactCenter.JRC_CONTACT_CENTER,
    NATIVE_PABX: {
      ...jrcContactCenter.JRC_CONTACT_CENTER.NATIVE_PABX,
      ...jrcContactCenterNavigation.JRC_CONTACT_CENTER.NATIVE_PABX,
    },
  },
};

export default {
  ...jrcMigrations,
  ...relationshipSurveyModels,
  ...jrcOperator,
  ...jrcApprovals,
  ...jrcHome,
  ...jrcBroker,
  ...calls,
  ...voiceV4,
  ...localizedContactCenter,
  ...jrcNico,
  ...jrcNicoHelpdesk,
  ...crm,
  ...jrcServiceDesk,
  ...advancedFilters,
  ...agentBots,
  ...agentMgmt,
  ...attributesMgmt,
  ...auditLogs,
  ...automation,
  ...bulkActions,
  ...campaign,
  ...cannedMgmt,
  ...chatlist,
  ...companies,
  ...components,
  ...contact,
  ...contactFilters,
  ...contentTemplates,
  ...conversation,
  ...csatMgmt,
  ...customRole,
  ...datePicker,
  ...emoji,
  ...general,
  ...generalSettings,
  ...helpCenter,
  ...inbox,
  ...inboxMgmt,
  ...integrationApps,
  ...integrations,
  ...labelsMgmt,
  ...login,
  ...macros,
  ...mfa,
  ...onboarding,
  ...report,
  ...resetPassword,
  ...search,
  ...setNewPassword,
  ...sessionLimit,
  ...settings,
  ...signup,
  ...sla,
  ...snooze,
  ...teamsSettings,
  ...webhooks,
  ...whatsappTemplates,
  ...whatsappCalling,
  ...yearInReview,
};
