import { flushPromises, shallowMount } from '@vue/test-utils';
import { vi } from 'vitest';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import { emitter } from 'shared/helpers/mitt';
import TicketCockpit from '../TicketCockpit.vue';

const mocks = vi.hoisted(() => ({
  checkPermissions: vi.fn(),
  dispatch: vi.fn(),
  read: vi.fn(),
}));
vi.mock('vue-router', () => ({ useRouter: () => ({}) }));
vi.mock('dashboard/composables/usePolicy', () => ({
  usePolicy: () => ({ checkPermissions: mocks.checkPermissions }),
}));
vi.mock('dashboard/api/serviceDeskCockpit', () => ({
  default: { read: mocks.read },
}));
vi.mock('dashboard/composables/store', () => ({
  useStore: () => ({ dispatch: mocks.dispatch }),
}));
vi.mock('../../helpers/cockpitContract', () => ({
  decodeCockpit: payload => payload,
}));
vi.mock('../../composables/useServiceDesk', () => ({
  useServiceDesk: () => ({
    state: { status: 'ready', context: { account_id: '1' } },
  }),
}));

const composer = {
  name: 'ComposeConversation',
  props: [
    'contactId',
    'inlineContact',
    'inboxFilter',
    'linkedConversation',
    'submitHandler',
  ],
  template: '<textarea data-native-composer />',
};
const link = {
  id: '44',
  display_id: '17',
  inbox_id: '32',
  channel: 'email',
  customer_recipient: true,
};
const timeline = {
  name: 'TicketTimeline',
  props: ['conversations', 'sentConversation', 'revision'],
  template:
    '<section data-conversations><slot name="composer" :conversation="{ conversationId: \'44\' }" /></section>',
};
const requester = {
  id: '12',
  name: 'Test requester',
  email: 'test@example.com',
  phone_number: '+5511999999999',
};
const render = contact =>
  shallowMount(TicketCockpit, {
    props: {
      mode: 'communication',
      ticket: {
        id: '21',
        account_id: '1',
        permissions: { view_conversations: true, link_conversation: true },
        requester: contact,
      },
    },
    global: {
      stubs: {
        TicketConversationComposer: false,
        ComposeConversation: composer,
        TicketTimeline: timeline,
      },
    },
  });

beforeEach(() => {
  vi.clearAllMocks();
  mocks.checkPermissions.mockReturnValue(true);
  mocks.read.mockResolvedValue({ conversations: [link] });
});

it('updates a linked incoming conversation in place and leaves the editor visible if refresh fails', async () => {
  const wrapper = render(requester);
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
  expect(wrapper.get('[data-native-composer]').exists()).toBe(true);
  expect(wrapper.getComponent(timeline).props('revision')).toBe(1);
  wrapper.unmount();
});

it('renders the native composer inside the timeline and only offers customer channels', async () => {
  const wrapper = render(requester);
  await flushPromises();
  const existing = wrapper.getComponent(composer);
  expect(existing.props('contactId')).toBe('12');
  expect(existing.props('inlineContact')).toEqual(requester);
  expect(
    wrapper.get('[data-conversations] [data-native-composer]').exists()
  ).toBe(true);
  expect(wrapper.find('dialog').exists()).toBe(false);
  const filter = existing.props('inboxFilter');
  expect(filter({ channel_type: 'Channel::Whatsapp' })).toBe(true);
  expect(filter({ channel_type: 'Channel::Email' })).toBe(true);
  expect(filter({ channel_type: 'Channel::WebWidget' })).toBe(false);
  await wrapper.setProps({
    ticket: { ...wrapper.props('ticket'), requester: null },
  });
  expect(wrapper.findComponent(composer).exists()).toBe(false);
  wrapper.unmount();
});

it('submits to the selected linked inbox and reloads the history in the same panel', async () => {
  const wrapper = render(requester);
  await flushPromises();
  const native = wrapper.getComponent(composer);
  expect(native.props('linkedConversation')).toEqual(link);
  const payload = { inboxId: 32, contactId: 12, message: { content: 'Hello' } };
  mocks.dispatch.mockResolvedValue({ id: 17 });
  const result = await native.props('submitHandler')({
    payload,
    isFromWhatsApp: false,
  });
  expect(mocks.dispatch).toHaveBeenCalledWith('contactConversations/create', {
    params: {
      ...payload,
      serviceDeskTicketId: '21',
      serviceDeskConversationId: '44',
    },
    isFromWhatsApp: false,
  });
  native.vm.$emit('submitted', result);
  await flushPromises();
  expect(wrapper.getComponent(timeline).props('sentConversation')).toEqual({
    id: '44',
  });
  expect(wrapper.getComponent(timeline).props('revision')).toBe(1);
  await wrapper.setProps({
    ticket: {
      ...wrapper.props('ticket'),
      permissions: { view_conversations: true, link_conversation: false },
    },
  });
  expect(wrapper.findComponent(composer).exists()).toBe(false);
  wrapper.unmount();
});
