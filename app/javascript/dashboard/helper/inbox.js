export const INBOX_TYPES = {
  WEB: 'Channel::WebWidget',
  FB: 'Channel::FacebookPage',
  TWITTER: 'Channel::TwitterProfile',
  TWILIO: 'Channel::TwilioSms',
  WHATSAPP: 'Channel::Whatsapp',
  API: 'Channel::Api',
  EMAIL: 'Channel::Email',
  TELEGRAM: 'Channel::Telegram',
  LINE: 'Channel::Line',
  SMS: 'Channel::Sms',
  INSTAGRAM: 'Channel::Instagram',
  TIKTOK: 'Channel::Tiktok',
};

// Short channel-type slugs used to identify a channel without leaning on its
// Channel:: class name — e.g. onboarding channel cards and OAuth provider maps.
export const CHANNEL_TYPES = {
  WEBSITE: 'website',
  WHATSAPP: 'whatsapp',
  FACEBOOK: 'facebook',
  INSTAGRAM: 'instagram',
  TIKTOK: 'tiktok',
  TELEGRAM: 'telegram',
  LINE: 'line',
  GMAIL: 'gmail',
  OUTLOOK: 'outlook',
  SMS: 'sms',
  API: 'api',
  VOICE: 'voice',
  EMAIL: 'email',
};

// Add providers here as they gain voice capability (e.g., WhatsApp Cloud, Twilio WhatsApp)
export const VOICE_CALL_PROVIDERS = {
  TWILIO: 'twilio',
  WHATSAPP: 'whatsapp',
};

export const getVoiceCallProvider = inbox => {
  if (!inbox) return null;

  // Callers pass either snake_case (raw API) or camelCase (after camelcaseKeys) shapes.
  const channelType = inbox.channel_type || inbox.channelType;
  const voiceEnabled = inbox.voice_enabled || inbox.voiceEnabled;

  if (!voiceEnabled) return null;

  if (channelType === INBOX_TYPES.TWILIO) return VOICE_CALL_PROVIDERS.TWILIO;
  if (channelType === INBOX_TYPES.WHATSAPP)
    return VOICE_CALL_PROVIDERS.WHATSAPP;

  return null;
};

export const isVoiceCallEnabled = inbox => getVoiceCallProvider(inbox) !== null;

// Combined channel + voice-wave badge glyph per voice-call provider.
export const VOICE_CALL_ICONS = {
  [VOICE_CALL_PROVIDERS.WHATSAPP]: 'i-woot-whatsapp-voice',
  [VOICE_CALL_PROVIDERS.TWILIO]: 'i-woot-voice-call',
};

export const getVoiceCallIcon = provider =>
  VOICE_CALL_ICONS[provider] ?? VOICE_CALL_ICONS[VOICE_CALL_PROVIDERS.TWILIO];

export const TWILIO_CHANNEL_MEDIUM = {
  WHATSAPP: 'whatsapp',
  SMS: 'sms',
};

const normalizedInboxValue = value => String(value || '').toLowerCase();

export const isBrokerQrInbox = inbox =>
  (inbox?.channel_type || inbox?.channelType) === INBOX_TYPES.API &&
  (inbox?.jrc_broker_bound === true || inbox?.jrcBrokerBound === true);

// JrcBroker::MessageMedia::MAX_ATTACHMENT_BYTES in MiB.
export const BROKER_QR_ATTACHMENT_LIMIT_MIB = 20;

export const isWhatsAppInbox = inbox => {
  const channelType = inbox?.channelType || inbox?.channel_type;
  const medium = normalizedInboxValue(inbox?.medium);

  if (channelType === INBOX_TYPES.WHATSAPP) return true;
  if (
    channelType === INBOX_TYPES.TWILIO &&
    medium === TWILIO_CHANNEL_MEDIUM.WHATSAPP
  ) {
    return true;
  }
  if (channelType !== INBOX_TYPES.API) return false;
  if (isBrokerQrInbox(inbox)) return true;

  const attributes =
    inbox?.additionalAttributes || inbox?.additional_attributes || {};
  const integrationMarkers = [
    attributes.provider,
    attributes.integration,
    attributes.integration_provider,
    attributes.integrationProvider,
    attributes.channel,
    attributes.channel_type,
    attributes.channelType,
    attributes.medium,
  ].map(normalizedInboxValue);

  return (
    integrationMarkers.some(value =>
      ['whatsapp', 'evolution', 'evolution_api'].includes(value)
    ) || /whats\s*app/i.test(inbox?.name || '')
  );
};

export const getInboxChannelKey = inbox => {
  if (isWhatsAppInbox(inbox)) return CHANNEL_TYPES.WHATSAPP;

  const channelType = inbox?.channelType || inbox?.channel_type;
  const channelMap = {
    [INBOX_TYPES.EMAIL]: CHANNEL_TYPES.EMAIL,
    [INBOX_TYPES.INSTAGRAM]: CHANNEL_TYPES.INSTAGRAM,
    [INBOX_TYPES.FB]: CHANNEL_TYPES.FACEBOOK,
    [INBOX_TYPES.WEB]: CHANNEL_TYPES.WEBSITE,
    [INBOX_TYPES.TELEGRAM]: CHANNEL_TYPES.TELEGRAM,
    [INBOX_TYPES.LINE]: CHANNEL_TYPES.LINE,
    [INBOX_TYPES.TIKTOK]: CHANNEL_TYPES.TIKTOK,
    [INBOX_TYPES.SMS]: CHANNEL_TYPES.SMS,
    [INBOX_TYPES.TWILIO]: CHANNEL_TYPES.SMS,
    [INBOX_TYPES.API]: CHANNEL_TYPES.API,
  };

  return channelMap[channelType] || CHANNEL_TYPES.API;
};

export const INBOX_CHANNEL_PRESENTATION = {
  [CHANNEL_TYPES.WHATSAPP]: {
    label: 'WhatsApp',
    icon: 'i-ri-whatsapp-fill',
    iconClass: 'text-n-teal-10',
  },
  [CHANNEL_TYPES.EMAIL]: {
    label: 'E-mail',
    icon: 'i-lucide-mail',
    iconClass: 'text-n-blue-10',
  },
  [CHANNEL_TYPES.INSTAGRAM]: {
    label: 'Instagram',
    icon: 'i-ri-instagram-fill',
    iconClass: 'text-n-ruby-10',
  },
  [CHANNEL_TYPES.FACEBOOK]: {
    label: 'Facebook',
    icon: 'i-ri-messenger-fill',
    iconClass: 'text-n-blue-10',
  },
  [CHANNEL_TYPES.WEBSITE]: {
    label: 'Chat do site',
    icon: 'i-lucide-message-circle',
    iconClass: 'text-n-blue-11',
  },
  [CHANNEL_TYPES.TELEGRAM]: {
    label: 'Telegram',
    icon: 'i-ri-telegram-fill',
    iconClass: 'text-n-blue-10',
  },
  [CHANNEL_TYPES.LINE]: {
    label: 'LINE',
    icon: 'i-ri-line-fill',
    iconClass: 'text-n-teal-10',
  },
  [CHANNEL_TYPES.TIKTOK]: {
    label: 'TikTok',
    icon: 'i-ri-tiktok-fill',
    iconClass: 'text-n-slate-12',
  },
  [CHANNEL_TYPES.SMS]: {
    label: 'SMS',
    icon: 'i-lucide-message-square-text',
    iconClass: 'text-n-violet-10',
  },
  [CHANNEL_TYPES.API]: {
    label: 'Canal da API',
    icon: 'i-lucide-plug-zap',
    iconClass: 'text-n-amber-10',
  },
};

export const getInboxVoiceIcon = (channelType, medium) => {
  const isWhatsapp =
    channelType === INBOX_TYPES.WHATSAPP ||
    (channelType === INBOX_TYPES.TWILIO &&
      medium === TWILIO_CHANNEL_MEDIUM.WHATSAPP);
  return getVoiceCallIcon(
    isWhatsapp ? VOICE_CALL_PROVIDERS.WHATSAPP : VOICE_CALL_PROVIDERS.TWILIO
  );
};

const INBOX_ICON_MAP_FILL = {
  [INBOX_TYPES.WEB]: 'i-ri-global-fill',
  [INBOX_TYPES.FB]: 'i-ri-messenger-fill',
  [INBOX_TYPES.TWITTER]: 'i-ri-twitter-x-fill',
  [INBOX_TYPES.WHATSAPP]: 'i-ri-whatsapp-fill',
  [INBOX_TYPES.API]: 'i-ri-cloudy-fill',
  [INBOX_TYPES.EMAIL]: 'i-ri-mail-fill',
  [INBOX_TYPES.TELEGRAM]: 'i-ri-telegram-fill',
  [INBOX_TYPES.LINE]: 'i-ri-line-fill',
  [INBOX_TYPES.INSTAGRAM]: 'i-ri-instagram-fill',
  [INBOX_TYPES.TIKTOK]: 'i-ri-tiktok-fill',
};

const DEFAULT_ICON_FILL = 'i-ri-chat-1-fill';

const INBOX_ICON_MAP_LINE = {
  [INBOX_TYPES.WEB]: 'i-woot-website',
  [INBOX_TYPES.FB]: 'i-woot-messenger',
  [INBOX_TYPES.TWITTER]: 'i-woot-x',
  [INBOX_TYPES.WHATSAPP]: 'i-woot-whatsapp',
  [INBOX_TYPES.API]: 'i-woot-api',
  [INBOX_TYPES.EMAIL]: 'i-woot-mail',
  [INBOX_TYPES.TELEGRAM]: 'i-woot-telegram',
  [INBOX_TYPES.LINE]: 'i-woot-line',
  [INBOX_TYPES.INSTAGRAM]: 'i-woot-instagram',
  [INBOX_TYPES.TIKTOK]: 'i-woot-tiktok',
};

const DEFAULT_ICON_LINE = 'i-ri-chat-1-line';

export const getInboxSource = (type, phoneNumber, inbox) => {
  switch (type) {
    case INBOX_TYPES.WEB:
      return inbox.website_url || '';

    case INBOX_TYPES.TWILIO:
    case INBOX_TYPES.WHATSAPP:
      return phoneNumber || '';

    case INBOX_TYPES.EMAIL:
      return inbox.email || '';

    default:
      return '';
  }
};
export const getReadableInboxByType = (type, phoneNumber) => {
  switch (type) {
    case INBOX_TYPES.WEB:
      return 'livechat';

    case INBOX_TYPES.FB:
      return 'facebook';

    case INBOX_TYPES.TWITTER:
      return 'twitter';

    case INBOX_TYPES.TWILIO:
      return phoneNumber?.startsWith('whatsapp') ? 'whatsapp' : 'sms';

    case INBOX_TYPES.WHATSAPP:
      return 'whatsapp';

    case INBOX_TYPES.API:
      return 'api';

    case INBOX_TYPES.EMAIL:
      return 'email';

    case INBOX_TYPES.TELEGRAM:
      return 'telegram';

    case INBOX_TYPES.LINE:
      return 'line';

    default:
      return 'chat';
  }
};

export const getInboxClassByType = (type, phoneNumber) => {
  switch (type) {
    case INBOX_TYPES.WEB:
      return 'globe-desktop';

    case INBOX_TYPES.FB:
      return 'brand-facebook';

    case INBOX_TYPES.TWITTER:
      return 'brand-twitter';

    case INBOX_TYPES.TWILIO:
      return phoneNumber?.startsWith('whatsapp')
        ? 'brand-whatsapp'
        : 'brand-sms';

    case INBOX_TYPES.WHATSAPP:
      return 'brand-whatsapp';

    case INBOX_TYPES.API:
      return 'cloud';

    case INBOX_TYPES.EMAIL:
      return 'mail';

    case INBOX_TYPES.TELEGRAM:
      return 'brand-telegram';

    case INBOX_TYPES.LINE:
      return 'brand-line';

    case INBOX_TYPES.INSTAGRAM:
      return 'brand-instagram';

    case INBOX_TYPES.TIKTOK:
      return 'brand-tiktok';

    default:
      return 'chat';
  }
};

export const getInboxIconByType = (
  type,
  medium,
  variant = 'fill',
  voiceEnabled = false
) => {
  if (voiceEnabled) return getInboxVoiceIcon(type, medium);

  const iconMap =
    variant === 'fill' ? INBOX_ICON_MAP_FILL : INBOX_ICON_MAP_LINE;
  const defaultIcon =
    variant === 'fill' ? DEFAULT_ICON_FILL : DEFAULT_ICON_LINE;

  // Special case for Twilio (whatsapp and sms)
  if (type === INBOX_TYPES.TWILIO && medium === 'whatsapp') {
    return iconMap[INBOX_TYPES.WHATSAPP];
  }

  return iconMap[type] ?? defaultIcon;
};

export const getInboxWarningIconClass = (type, reauthorizationRequired) => {
  const allowedInboxTypes = [INBOX_TYPES.FB, INBOX_TYPES.EMAIL];
  if (allowedInboxTypes.includes(type) && reauthorizationRequired) {
    return 'warning';
  }
  return '';
};
