import { MESSAGE_TYPE } from 'shared/constants/messages';
import { DashboardAudioNotificationHelper } from 'dashboard/helper/AudioAlerts/DashboardAudioNotificationHelper';

vi.mock('dashboard/store', () => ({ default: {} }));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/helper/AudioAlerts/faviconHelper', () => ({
  initFaviconSwitcher: vi.fn(),
  showBadgeOnFavicon: vi.fn(),
}));
vi.mock('dashboard/helper/AudioAlerts/WindowVisibilityHelper', () => ({
  default: { isWindowVisible: () => true },
}));

describe('DashboardAudioNotificationHelper', () => {
  it('initializes the default tone, plays for an incoming message and respects mute', async () => {
    const load = vi.fn();
    const play = vi.fn().mockResolvedValue(undefined);
    const audio = vi.fn(function Audio() {
      this.load = load;
      this.play = play;
    });
    vi.stubGlobal('Audio', audio);

    try {
      const helper = new DashboardAudioNotificationHelper({});
      helper.store.isMessageFromMyInbox = vi
        .fn()
        .mockResolvedValueOnce(false)
        .mockResolvedValue(true);
      helper.store.hasConversationPermission = vi.fn(() => true);
      helper.store.isMessageFromCurrentConversation = vi.fn(() => false);
      helper.store.isMessageFromPendingConversation = vi.fn(() => false);
      const currentUser = { id: 1 };
      const message = {
        message_type: MESSAGE_TYPE.INCOMING,
        conversation_id: 10,
        sender: { id: 2 },
      };

      helper.set({
        currentUser,
        audioAlertType: 'all',
        alwaysPlayAudioAlert: true,
      });
      expect(audio).toHaveBeenCalledWith('/audio/dashboard/ding.mp3');
      expect(load).toHaveBeenCalledOnce();
      await helper.onNewMessage(message);
      expect(play).not.toHaveBeenCalled();
      await helper.onNewMessage(message);
      expect(play).toHaveBeenCalledOnce();

      helper.set({
        currentUser,
        audioAlertType: 'none',
        alwaysPlayAudioAlert: true,
      });
      await helper.onNewMessage(message);
      expect(play).toHaveBeenCalledOnce();
    } finally {
      vi.unstubAllGlobals();
    }
  });
});
