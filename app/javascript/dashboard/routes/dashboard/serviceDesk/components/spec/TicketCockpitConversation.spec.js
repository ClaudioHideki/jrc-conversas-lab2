import { flushPromises, shallowMount } from '@vue/test-utils';
import { vi } from 'vitest';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import { emitter } from 'shared/helpers/mitt';
import TicketCockpit from '../TicketCockpit.vue';

const mocks = vi.hoisted(() => ({
  dispatch: vi.fn(),
  lookup: vi.fn(),
  push: vi.fn(),
  read: vi.fn(),
  updateContact: vi.fn(),
}));
vi.mock('vue-router', () => ({ useRouter: () => ({ push: mocks.push }) }));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/api/serviceDeskCockpit', () => ({
  default: { read: mocks.read },
}));
vi.mock('dashboard/api/contacts', () => ({
  default: { update: mocks.updateContact },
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
  template: '<section><slot name="reply" /></section>',
};
const requester = {
  id: '12',
  name: 'Test requester',
  email: 'test@example.com',
  phone_number: '+5511999999999',
};
const replyInboxLookup = { serviceDeskReply: true };
const emailInboxes = [
  {
    id: 31,
    name: 'Agent email',
    channelType: 'Channel::Email',
    serviceDeskReplyChannel: 'email',
  },
  {
    id: 32,
    name: 'Support email',
    channelType: 'Channel::Email',
    serviceDeskReplyChannel: 'email',
  },
];
const whatsappInbox = {
  id: 33,
  name: 'Support WhatsApp',
  channelType: 'Channel::Api',
  jrcBrokerBound: true,
  serviceDeskReplyChannel: 'whatsapp',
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
  mocks.read.mockResolvedValue({ conversations: [link] });
  mocks.lookup.mockResolvedValue([
    ...emailInboxes,
    whatsappInbox,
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
  expect(wrapper.find('textarea').exists()).toBe(true);
  expect(wrapper.getComponent(timeline).props('revision')).toBe(1);
  wrapper.unmount();
});

it('refreshes the ticket files when an attachment changes on an authorized conversation', async () => {
  const wrapper = render();
  await flushPromises();
  expect(wrapper.findComponent({ name: 'RecipientPreferences' }).exists()).toBe(
    false
  );
  emitter.emit(BUS_EVENTS.MESSAGE_ATTACHMENTS_CHANGED, {
    accountId: 2,
    displayId: 17,
  });
  emitter.emit(BUS_EVENTS.MESSAGE_ATTACHMENTS_CHANGED, {
    accountId: 1,
    displayId: 18,
  });
  expect(mocks.read).toHaveBeenCalledTimes(1);

  emitter.emit(BUS_EVENTS.MESSAGE_ATTACHMENTS_CHANGED, {
    accountId: 1,
    displayId: 17,
  });
  await flushPromises();
  expect(wrapper.getComponent(timeline).props('revision')).toBe(1);
  expect(wrapper.emitted('conversationRefreshed')).toHaveLength(1);
  wrapper.unmount();
});

it('refreshes when the linked conversation receives an outgoing delivery update', async () => {
  const wrapper = render();
  await flushPromises();
  emitter.emit(BUS_EVENTS.OUTGOING_MESSAGE_CHANGED, {
    accountId: 2,
    displayId: 17,
  });
  emitter.emit(BUS_EVENTS.OUTGOING_MESSAGE_CHANGED, {
    accountId: 1,
    displayId: 18,
  });
  expect(mocks.read).toHaveBeenCalledTimes(1);

  emitter.emit(BUS_EVENTS.OUTGOING_MESSAGE_CHANGED, {
    accountId: 1,
    displayId: 17,
  });
  await flushPromises();
  expect(wrapper.getComponent(timeline).props('revision')).toBe(1);
  wrapper.unmount();
});

it('sends email from the same ticket and refreshes the timeline after the reply', async () => {
  const wrapper = render();
  await flushPromises();
  expect(mocks.lookup).toHaveBeenCalledExactlyOnceWith(
    requester.id,
    replyInboxLookup
  );
  expect(wrapper.find('[contenteditable], [role="dialog"]').exists()).toBe(
    false
  );
  expect(mocks.dispatch).not.toHaveBeenCalled();

  await wrapper.get('textarea').setValue('Customer reply');
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(mocks.dispatch).toHaveBeenCalledExactlyOnceWith(
    'contactConversations/create',
    {
      params: {
        contactId: '12',
        inboxId: 32,
        serviceDeskTicketId: '21',
        serviceDeskConversationId: '44',
        mailSubject: 'Ticket subject',
        message: { content: 'Customer reply' },
        files: [],
      },
      isFromWhatsApp: false,
    }
  );
  expect(mocks.push).not.toHaveBeenCalled();
  expect(wrapper.getComponent(timeline).props('revision')).toBe(1);
  expect(wrapper.get('textarea').element.value).toBe('');
  wrapper.unmount();
});

it('offers both channels and sends through the selected WhatsApp inbox', async () => {
  const wrapper = render();
  await flushPromises();
  expect(wrapper.findAll('select')[1].element.selectedOptions[0].text).toBe(
    'Support email'
  );
  expect(wrapper.get('dd').text()).toBe(requester.email);
  await wrapper.get('select').setValue('whatsapp');
  expect(wrapper.findAll('dd').map(row => row.text())).toEqual([
    'Support WhatsApp',
    requester.phone_number,
  ]);
  await wrapper.get('textarea').setValue('WhatsApp reply');
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(mocks.dispatch).toHaveBeenCalledWith('contactConversations/create', {
    params: expect.objectContaining({
      inboxId: 33,
      message: { content: 'WhatsApp reply' },
    }),
    isFromWhatsApp: false,
  });
  wrapper.unmount();
});

it('lets the operator choose an authorized sender separately for WhatsApp and email', async () => {
  mocks.lookup.mockResolvedValueOnce([
    ...emailInboxes,
    whatsappInbox,
    {
      id: 35,
      name: 'Agent WhatsApp',
      channelType: 'Channel::Api',
      jrcBrokerBound: true,
      serviceDeskReplyChannel: 'whatsapp',
    },
    { id: 37, name: 'Disconnected WhatsApp', channelType: 'Channel::Api' },
    { id: 36, name: 'Portal', channelType: 'Channel::WebWidget' },
  ]);
  const wrapper = render();
  await flushPromises();
  const [channel, senderInbox] = wrapper.findAll('select');
  expect(senderInbox.element.value).toBe('32');
  await senderInbox.setValue('31');
  expect(senderInbox.element.selectedOptions[0].text).toBe('Agent email');
  expect(wrapper.get('dd').text()).toBe(requester.email);

  await channel.setValue('whatsapp');
  const availableSenders = wrapper.findAll('select')[1];
  expect(
    Array.from(availableSenders.element.options).map(option => option.value)
  ).toEqual(['', '33', '35']);
  await wrapper.get('textarea').setValue('Reply from the selected inbox');
  await wrapper.get('form').trigger('submit');
  expect(mocks.dispatch).not.toHaveBeenCalled();

  await availableSenders.setValue('35');
  await channel.setValue('email');
  expect(wrapper.findAll('select')[1].element.value).toBe('31');
  await channel.setValue('whatsapp');
  expect(wrapper.findAll('select')[1].element.value).toBe('35');
  expect(wrapper.findAll('select')[1].element.selectedOptions[0].text).toBe(
    'Agent WhatsApp'
  );
  expect(wrapper.get('dd').text()).toBe(requester.phone_number);
  await wrapper.get('form').trigger('submit');
  await flushPromises();

  expect(mocks.dispatch).toHaveBeenCalledExactlyOnceWith(
    'contactConversations/create',
    expect.objectContaining({
      params: expect.objectContaining({
        inboxId: 35,
        contactId: requester.id,
        serviceDeskTicketId: '21',
        serviceDeskConversationId: undefined,
        message: { content: 'Reply from the selected inbox' },
      }),
    })
  );
  expect(mocks.push).not.toHaveBeenCalled();
  wrapper.unmount();
});

it('explains the server refusal and keeps the WhatsApp draft', async () => {
  const wrapper = render();
  await flushPromises();
  await wrapper.get('select').setValue('whatsapp');
  await wrapper.get('textarea').setValue('Draft to preserve');
  mocks.dispatch.mockRejectedValueOnce(
    new Error('Request failed', {
      cause: {
        response: { status: 422, data: { code: 'reply_channel_unavailable' } },
      },
    })
  );
  await wrapper.get('form').trigger('submit');
  await flushPromises();

  expect(wrapper.get('[role="alert"]').text()).toBe('Channel unavailable');
  expect(wrapper.get('textarea').element.value).toBe('Draft to preserve');
  expect(mocks.push).not.toHaveBeenCalled();
  wrapper.unmount();
});

it('adds the requester phone inline and keeps the WhatsApp draft until explicitly sent', async () => {
  const wrapper = render({ ...requester, phone_number: '' });
  mocks.updateContact.mockResolvedValueOnce({ data: { payload: requester } });
  await flushPromises();

  await wrapper.get('select').setValue('whatsapp');
  await wrapper.get('textarea').setValue('WhatsApp reply');
  expect(wrapper.get('p[role="status"]').text()).toBe('Recipient missing');
  expect(wrapper.get('button[type="submit"]').element.disabled).toBe(true);
  await wrapper.get('p[role="status"] + button').trigger('click');
  const phoneInput = wrapper.get('input[type="tel"]');
  const phoneForm = wrapper.get('form:has(input[type="tel"])');
  await phoneInput.setValue('123');
  await phoneForm.trigger('submit');
  expect(mocks.updateContact).not.toHaveBeenCalled();
  await phoneInput.setValue('(11) 99999-9999');
  await phoneForm.trigger('submit');
  await flushPromises();

  expect(mocks.updateContact).toHaveBeenCalledExactlyOnceWith(requester.id, {
    phone_number_if_missing: requester.phone_number,
  });
  expect(wrapper.emitted('requesterUpdated')).toHaveLength(1);
  expect(mocks.lookup.mock.calls).toEqual([
    [requester.id, replyInboxLookup],
    [requester.id, replyInboxLookup],
  ]);
  expect(wrapper.find('input[type="tel"]').exists()).toBe(false);
  expect(wrapper.get('textarea').element.value).toBe('WhatsApp reply');
  expect(wrapper.get('select').element.value).toBe('whatsapp');
  expect(wrapper.get('button[type="submit"]').element.disabled).toBe(false);
  expect(mocks.dispatch).not.toHaveBeenCalled();
  expect(mocks.push).not.toHaveBeenCalled();

  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(mocks.dispatch).toHaveBeenCalledExactlyOnceWith(
    'contactConversations/create',
    expect.objectContaining({
      params: expect.objectContaining({
        contactId: requester.id,
        inboxId: 33,
        message: { content: 'WhatsApp reply' },
      }),
    })
  );
  wrapper.unmount();
});

it('allows replies to an already linked inbox even without permission to add new links', async () => {
  const wrapper = render({ ...requester, phone_number: '' });
  await flushPromises();
  await wrapper.setProps({
    ticket: {
      ...wrapper.props('ticket'),
      permissions: { view_conversations: true },
    },
  });
  expect(wrapper.findAll('option').map(option => option.element.value)).toEqual(
    ['email', 'whatsapp']
  );
  await wrapper.get('textarea').setValue('Linked reply');
  await wrapper.get('form').trigger('submit');
  await flushPromises();
  expect(mocks.dispatch).toHaveBeenCalledExactlyOnceWith(
    'contactConversations/create',
    {
      params: expect.objectContaining({ serviceDeskConversationId: '44' }),
      isFromWhatsApp: false,
    }
  );
  await wrapper.get('select').setValue('whatsapp');
  expect(wrapper.get('p[role="status"]').exists()).toBe(true);
  wrapper.unmount();
});

it('registers the missing requester email and opens a conversation without sending the draft', async () => {
  mocks.read.mockResolvedValue({ conversations: [] });
  mocks.lookup.mockResolvedValue([emailInboxes[0]]);
  mocks.updateContact.mockResolvedValueOnce({ data: { payload: requester } });
  const wrapper = render({ ...requester, email: '' });
  await flushPromises();

  await wrapper.get('textarea').setValue('Draft stays in the ticket');
  await wrapper.get('p[role="status"] + button').trigger('click');
  await wrapper.get('input[type="email"]').setValue('Test@Example.com');
  await wrapper.get('form:has(input[type="email"])').trigger('submit');
  await flushPromises();

  expect(mocks.updateContact).toHaveBeenCalledExactlyOnceWith(requester.id, {
    email_if_missing: requester.email,
  });
  expect(mocks.dispatch).not.toHaveBeenCalled();
  const open = wrapper
    .findAll('button')
    .find(item => item.text() === 'Open conversation in JRC');
  await open.trigger('click');
  await flushPromises();

  expect(mocks.dispatch).toHaveBeenCalledExactlyOnceWith(
    'contactConversations/create',
    {
      params: {
        contactId: requester.id,
        inboxId: 31,
        serviceDeskTicketId: '21',
        serviceDeskConversationId: undefined,
        mailSubject: 'Ticket subject',
        serviceDeskOpen: true,
      },
      isFromWhatsApp: false,
    }
  );
  expect(wrapper.getComponent(timeline).props('revision')).toBe(1);
  expect(wrapper.get('textarea').element.value).toBe(
    'Draft stays in the ticket'
  );
  expect(mocks.push).not.toHaveBeenCalled();
  wrapper.unmount();
});
