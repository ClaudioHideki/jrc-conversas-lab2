import { flushPromises, shallowMount } from '@vue/test-utils';
import { vi } from 'vitest';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import { emitter } from 'shared/helpers/mitt';
import TicketCockpit from '../TicketCockpit.vue';

const mocks = vi.hoisted(() => ({
  checkPermissions: vi.fn(),
  dispatch: vi.fn(),
  lookup: vi.fn(),
  push: vi.fn(),
  read: vi.fn(),
}));
vi.mock('vue-router', () => ({ useRouter: () => ({ push: mocks.push }) }));
vi.mock('dashboard/composables/usePolicy', () => ({
  usePolicy: () => ({ checkPermissions: mocks.checkPermissions }),
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/api/serviceDeskCockpit', () => ({
  default: { read: mocks.read },
}));
vi.mock('dashboard/composables/store', () => ({
  useStore: () => ({ dispatch: mocks.dispatch }),
  useMapGetter: () => ({ value: [] }),
}));
vi.mock(
  'dashboard/components-next/NewConversation/helpers/composeConversationHelper',
  async importOriginal => ({
    ...(await importOriginal()),
    fetchContactableInboxes: mocks.lookup,
  })
);
vi.mock('../../helpers/cockpitContract', () => ({
  decodeCockpit: payload => payload,
}));
vi.mock('../../composables/useServiceDesk', () => ({
  useServiceDesk: () => ({
    state: { status: 'ready', context: { account_id: '1' } },
  }),
}));

const link = {
  id: '44',
  display_id: '17',
  inbox_id: '32',
  channel: 'email',
  customer_recipient: true,
};
const timeline = {
  name: 'TicketTimeline',
  props: ['conversations', 'revision'],
  template:
    '<section><slot name="conversation-actions" :conversation="{ conversationId: \'44\' }" /></section>',
};
const requester = {
  id: '12',
  name: 'Test requester',
  email: 'test@example.com',
  phone_number: '+5511999999999',
};
const render = (contact = requester) =>
  shallowMount(TicketCockpit, {
    props: {
      mode: 'communication',
      ticket: {
        id: '21',
        account_id: '1',
        title: 'Ticket\n  subject',
        permissions: { view_conversations: true, link_conversation: true },
        requester: contact,
      },
    },
    global: {
      stubs: {
        TicketConversationActions: false,
        TicketTimeline: timeline,
        Button: {
          props: ['label', 'disabled'],
          template: '<button :disabled="disabled">{{ label }}</button>',
        },
      },
    },
  });

beforeEach(() => {
  vi.clearAllMocks();
  mocks.checkPermissions.mockReturnValue(true);
  mocks.read.mockResolvedValue({ conversations: [link] });
  mocks.lookup.mockResolvedValue([
    { id: 31, channelType: 'Channel::Email' },
    { id: 32, channelType: 'Channel::Email' },
    { id: 33, channelType: 'Channel::Whatsapp' },
    { id: 34, channelType: 'Channel::WebWidget' },
  ]);
  mocks.dispatch.mockResolvedValue({ id: 17, account_id: 1 });
});

it('updates a linked incoming conversation and keeps the actions available if a refresh fails', async () => {
  const wrapper = render();
  await flushPromises();
  const incoming = (accountId, displayId) =>
    emitter.emit(BUS_EVENTS.INCOMING_MESSAGE, { accountId, displayId });
  incoming(2, 17);
  incoming(1, 18);
  expect(mocks.read).toHaveBeenCalledTimes(1);
  incoming(1, 17);
  await flushPromises();
  expect(wrapper.getComponent(timeline).props('revision')).toBe(1);

  mocks.read.mockRejectedValueOnce(new Error('Temporary network error'));
  incoming(1, 17);
  await flushPromises();
  expect(wrapper.findAll('button')).toHaveLength(2);
  expect(wrapper.getComponent(timeline).props('revision')).toBe(1);
  wrapper.unmount();
});

it('shows only channel actions and opens the linked email for the requester without a message', async () => {
  const wrapper = render();
  await flushPromises();
  expect(mocks.lookup).toHaveBeenCalledExactlyOnceWith(requester.id);
  expect(
    wrapper.find('textarea, [contenteditable], [role="dialog"]').exists()
  ).toBe(false);
  expect(mocks.dispatch).not.toHaveBeenCalled();

  await wrapper.findAll('button')[1].trigger('click');
  await flushPromises();
  expect(mocks.dispatch).toHaveBeenCalledExactlyOnceWith(
    'contactConversations/create',
    {
      params: {
        contactId: '12',
        inboxId: 32,
        serviceDeskTicketId: '21',
        serviceDeskConversationId: '44',
        serviceDeskOpen: true,
        mailSubject: 'Ticket subject',
      },
    }
  );
  expect(mocks.push).toHaveBeenCalledExactlyOnceWith({
    name: 'inbox_conversation',
    params: { accountId: '1', conversation_id: 17 },
  });
  wrapper.unmount();
});

it('opens WhatsApp for a requester without email and never opens an inbox after permission loss', async () => {
  const wrapper = render({ ...requester, email: '' });
  await flushPromises();
  expect(wrapper.findAll('button')).toHaveLength(1);
  await wrapper.get('button').trigger('click');
  await flushPromises();
  expect(mocks.dispatch).toHaveBeenCalledWith('contactConversations/create', {
    params: expect.objectContaining({ inboxId: 33, serviceDeskOpen: true }),
  });
  await wrapper.setProps({
    ticket: {
      ...wrapper.props('ticket'),
      permissions: { view_conversations: true },
    },
  });
  expect(wrapper.find('button').exists()).toBe(false);
  wrapper.unmount();
});
