import { flushPromises, shallowMount } from '@vue/test-utils';
import { vi } from 'vitest';
import TicketCockpit from '../TicketCockpit.vue';

const mocks = vi.hoisted(() => ({
  selectContact: vi.fn(),
  checkPermissions: vi.fn(),
}));
vi.mock('vue-router', () => ({ useRouter: () => ({}) }));
vi.mock('dashboard/composables/usePolicy', () => ({
  usePolicy: () => ({ checkPermissions: mocks.checkPermissions }),
}));
vi.mock('dashboard/api/serviceDeskCockpit', () => ({
  default: { read: async () => ({ conversations: [] }) },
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
  props: ['contactId'],
  methods: { selectContact: mocks.selectContact },
  template: '<div><slot name="trigger" /></div>',
};
const render = requester =>
  shallowMount(TicketCockpit, {
    props: {
      mode: 'communication',
      ticket: {
        id: '21',
        account_id: '1',
        permissions: { view_conversations: true },
        requester,
      },
    },
    global: {
      stubs: {
        ComposeConversation: composer,
        Button: { template: '<button type="button" />' },
      },
    },
  });

it('preselects the existing requester and leaves native contact search open when no requester is linked', async () => {
  mocks.checkPermissions.mockReturnValue(true);
  const requester = { id: '12', name: 'Test requester' };
  const wrapper = render(requester);
  await flushPromises();
  const existing = wrapper.getComponent(composer);
  expect(existing.props('contactId')).toBe('12');
  await existing.get('button').trigger('click');
  expect(mocks.selectContact).toHaveBeenCalledExactlyOnceWith(requester);
  await wrapper.setProps({
    ticket: { ...wrapper.props('ticket'), requester: null },
  });
  const withoutContact = wrapper.getComponent(composer);
  expect(withoutContact.props('contactId')).toBeUndefined();
  await withoutContact.get('button').trigger('click');
  expect(mocks.selectContact).toHaveBeenCalledTimes(1);
  wrapper.unmount();
});
