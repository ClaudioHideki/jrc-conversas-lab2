import { flushPromises, mount } from '@vue/test-utils';
import { describe, expect, it, vi } from 'vitest';
import API from 'dashboard/api/serviceDeskCockpit';
import ReplyIdentityPanel from '../ReplyIdentityPanel.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/serviceDeskCockpit', () => ({
  default: { replyIdentity: vi.fn(), confirmReplyIdentity: vi.fn() },
}));

const ticket = {
  id: '20',
  account_id: '1',
  permissions: { manage_reply_identity: true },
};

describe('ReplyIdentityPanel', () => {
  it('lists authorized destinations and submits only the explicitly chosen contact and conversation', async () => {
    API.replyIdentity.mockImplementation(async (_account, _ticket, inbox) =>
      inbox
        ? {
            shared: true,
            candidates: [
              {
                id: '31',
                name: 'Synthetic person',
                kind: 'person',
                conversations: [{ id: '44', number: '9' }],
              },
              {
                id: '32',
                name: 'Synthetic office',
                kind: 'organization',
                conversations: [],
              },
            ],
          }
        : {
            inboxes: [
              { id: '10', name: 'Synthetic support', channel: 'whatsapp' },
            ],
          }
    );
    const wrapper = mount(ReplyIdentityPanel, {
      props: { ticket },
      global: {
        stubs: {
          Button: {
            props: ['label', 'disabled'],
            template: '<button :disabled="disabled">{{ label }}</button>',
          },
        },
      },
    });
    wrapper.get('details').element.open = true;
    await wrapper.get('details').trigger('toggle');
    await flushPromises();

    expect(wrapper.text()).toContain('Synthetic office');
    expect(wrapper.findAll('input[type="radio"]')).toHaveLength(1);
    expect(API.confirmReplyIdentity).not.toHaveBeenCalled();
    await wrapper.get('input[type="radio"]').setValue(true);
    await wrapper.get('textarea').setValue('Confirmed with the requester');
    await wrapper.get('button').trigger('click');
    await flushPromises();

    expect(API.confirmReplyIdentity).toHaveBeenCalledExactlyOnceWith(
      '1',
      '20',
      {
        inbox_id: '10',
        recipient_id: '31',
        conversation_id: '44',
        reason: 'Confirmed with the requester',
      },
      expect.any(AbortSignal)
    );
    await wrapper.setProps({
      ticket: { ...ticket, permissions: { manage_reply_identity: false } },
    });
    expect(wrapper.find('details').exists()).toBe(false);
    wrapper.unmount();
  });
});
