import { flushPromises, mount } from '@vue/test-utils';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { createI18n } from 'vue-i18n';
import JrcMeetingsAPI from 'dashboard/api/jrcMeetings';
import JrcMeetRooms from './JrcMeetRooms.vue';

vi.mock('dashboard/api/jrcMeetings', () => ({
  default: {
    list: vi.fn(),
    createMeeting: vi.fn(),
    start: vi.fn(),
    updateRoom: vi.fn(),
    removeRoom: vi.fn(),
    getModeratorInvite: vi.fn(),
    setModeratorPin: vi.fn(),
    revokeModeratorInvite: vi.fn(),
    minutesRecordings: vi.fn(),
    minutes: vi.fn(),
  },
}));

const meeting = {
  meeting_id: 'meeting-1',
  room_name: 'Reunião com cliente',
  guest_url: 'https://meet.example.test/join/guest-token',
  allow_guest_start: false,
};
const mountRooms = async () => {
  const wrapper = mount(JrcMeetRooms, {
    props: { accountId: '1' },
    global: { plugins: [createI18n({ legacy: false, locale: 'en' })] },
  });
  await flushPromises();
  return wrapper;
};

describe('JrcMeetRooms', () => {
  beforeEach(() => {
    vi.restoreAllMocks();
    vi.resetAllMocks();
    JrcMeetingsAPI.list.mockResolvedValue({ data: { items: [] } });
    Object.defineProperty(navigator, 'clipboard', {
      configurable: true,
      value: { writeText: vi.fn().mockResolvedValue(undefined) },
    });
  });

  it('uses the selected recording for minutes and requires explicit generation', async () => {
    JrcMeetingsAPI.list.mockResolvedValue({ data: { items: [meeting], minutes_available: true } });
    JrcMeetingsAPI.minutesRecordings.mockResolvedValue({ data: { items: [
      { record_id: 'recording-1', title: 'Reunião com cliente', can_generate_minutes: true },
      { record_id: 'recording-2', title: 'Reunião em andamento', can_generate_minutes: false },
    ] } });
    JrcMeetingsAPI.minutes.mockResolvedValueOnce({ data: { item: null } })
      .mockResolvedValueOnce({ data: { item: { status: 'QUEUED' } } })
      .mockResolvedValueOnce({ data: { item: { status: 'READY', transcript: 'Joana vai revisar.',
        minutes: { summary: 'Revisar relatório.', topics: [], decisions: [], actions: [], open_questions: [] } } } });
    const wrapper = await mountRooms();
    const click = async text => {
      await wrapper.findAll('button').find(button => button.text() === text).trigger('click');
      await flushPromises();
    };
    await click('Atas da sala');
    expect(wrapper.text()).toContain('Disponível após encerrar a reunião');
    await click('Gerar ata');
    expect(JrcMeetingsAPI.minutes).toHaveBeenCalledExactlyOnceWith('1', 'meeting-1', 'recording-1', false);
    await click('Confirmar e gerar ata');
    expect(JrcMeetingsAPI.minutes).toHaveBeenLastCalledWith('1', 'meeting-1', 'recording-1', true);
    expect(wrapper.text()).toContain('A ata está na fila ou em processamento.');
    await click('Atualizar situação');
    expect(JrcMeetingsAPI.minutes).toHaveBeenLastCalledWith('1', 'meeting-1', 'recording-1', false);
    expect(wrapper.text()).toContain('Joana vai revisar.');
  });

  it('creates a PIN-protected room and copies the guest invitation before starting', async () => {
    const wrapper = await mountRooms();
    JrcMeetingsAPI.createMeeting.mockResolvedValue({ data: meeting });

    await wrapper
      .get('[data-testid="meet-room-name"]')
      .setValue(meeting.room_name);
    await wrapper.get('[data-testid="meet-room-pin"]').setValue('123456');
    await wrapper.get('form').trigger('submit');
    await flushPromises();

    expect(JrcMeetingsAPI.createMeeting).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({
        room_name: meeting.room_name,
        access_code: '123456',
        allow_guest_start: true,
        request_id: expect.any(String),
      })
    );
    expect(JrcMeetingsAPI.start).not.toHaveBeenCalled();

    JrcMeetingsAPI.getModeratorInvite.mockResolvedValue({ data: {} });
    await wrapper
      .findAll('button')
      .find(button => button.text() === 'Convite')
      .trigger('click');
    await flushPromises();
    await wrapper.get('[data-testid="meet-copy"]').trigger('click');
    expect(navigator.clipboard.writeText).toHaveBeenCalledWith(
      wrapper.get('input[readonly]').element.value
    );
    expect(navigator.clipboard.writeText).toHaveBeenCalledWith(
      meeting.guest_url
    );
  });

  it('clears PIN when disabled and skips host waiting', async () => {
    const wrapper = await mountRooms();
    JrcMeetingsAPI.createMeeting.mockResolvedValue({ data: meeting });
    await wrapper
      .get('[data-testid="meet-room-name"]')
      .setValue(meeting.room_name);
    await wrapper.get('[data-testid="meet-room-pin"]').setValue('1234');
    await wrapper.get('[data-testid="meet-require-pin"]').setValue(false);
    expect(wrapper.find('[data-testid="meet-room-pin"]').exists()).toBe(false);
    expect(wrapper.find('select').exists()).toBe(false);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(JrcMeetingsAPI.createMeeting).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({ access_code: '', allow_guest_start: true })
    );
  });

  it('keeps PIN on rename and confirms removal of only the selected room', async () => {
    const other = { ...meeting, meeting_id: 'other', room_name: 'Other' };
    JrcMeetingsAPI.list.mockResolvedValue({
      data: { items: [{ ...meeting, code_required: true }, other] },
    });
    JrcMeetingsAPI.updateRoom.mockResolvedValue({
      data: { room_name: 'Edited' },
    });
    const wrapper = await mountRooms();
    await wrapper.findAll('[data-testid="meet-edit"]')[0].trigger('click');
    await wrapper.get('[data-testid="meet-room-name"]').setValue('Edited');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(JrcMeetingsAPI.updateRoom).toHaveBeenCalledWith(
      '1',
      meeting.meeting_id,
      { room_name: 'Edited' }
    );
    expect(JrcMeetingsAPI.createMeeting).not.toHaveBeenCalled();
    await wrapper.findAll('[data-testid="meet-remove"]')[0].trigger('click');
    expect(JrcMeetingsAPI.removeRoom).not.toHaveBeenCalled();
    await wrapper.get('[data-testid="confirm-remove"]').trigger('click');
    await flushPromises();
    expect(JrcMeetingsAPI.removeRoom).toHaveBeenCalledWith(
      '1',
      meeting.meeting_id
    );
    expect(wrapper.text()).toContain('Other');
    expect(wrapper.text()).not.toContain('Edited');
  });

  it('opens both invitations, saves an optional PIN and revokes only the moderator link', async () => {
    const moderator_invite_url =
      'https://meet.example.test/join/moderador#test-token';
    JrcMeetingsAPI.list.mockResolvedValue({ data: { items: [meeting] } });
    JrcMeetingsAPI.getModeratorInvite.mockResolvedValue({
      data: { moderator_invite_url, code_required: false },
    });
    JrcMeetingsAPI.setModeratorPin.mockResolvedValue({
      data: { moderator_invite_url, code_required: true },
    });
    JrcMeetingsAPI.revokeModeratorInvite.mockResolvedValue({
      data: { revoked: true },
    });
    const wrapper = await mountRooms();
    const button = label =>
      wrapper.findAll('button').find(item => item.text() === label);
    await button('Convite').trigger('click');
    await flushPromises();
    expect(
      wrapper.findAll('input[readonly]').map(input => input.element.value)
    ).toEqual([meeting.guest_url, moderator_invite_url]);
    const form = wrapper.findAll('form')[1];
    await form.get('input').setValue('849612');
    await form.trigger('submit');
    await flushPromises();
    expect(JrcMeetingsAPI.setModeratorPin).toHaveBeenCalledWith(
      '1',
      meeting.meeting_id,
      '849612'
    );
    await button('Revogar link').trigger('click');
    await flushPromises();
    expect(
      wrapper.findAll('input[readonly]').map(input => input.element.value)
    ).toEqual([meeting.guest_url]);
  });

  it('copies exactly the selected room URL when switching rooms', async () => {
    const other = {
      ...meeting,
      meeting_id: 'meeting-2',
      guest_url: 'https://meet.example.test/join/other--token_0',
    };
    JrcMeetingsAPI.list.mockResolvedValue({
      data: { items: [meeting, other] },
    });
    const wrapper = await mountRooms();
    JrcMeetingsAPI.getModeratorInvite.mockResolvedValue({ data: {} });
    const invitations = wrapper
      .findAll('button')
      .filter(button => button.text() === 'Convite');
    const copyForRoom = async index => {
      await invitations[index].trigger('click');
      await flushPromises();
      await wrapper.get('[data-testid="meet-copy"]').trigger('click');
    };
    await copyForRoom(1);
    await copyForRoom(0);
    await copyForRoom(1);
    expect(navigator.clipboard.writeText.mock.calls).toEqual([
      [other.guest_url],
      [meeting.guest_url],
      [other.guest_url],
    ]);
  });

  it('starts with the agent session in a newly opened tab', async () => {
    JrcMeetingsAPI.list.mockResolvedValue({ data: { items: [meeting] } });
    const url =
      'https://meet.example.test/engine/?access_token=moderator-token';
    JrcMeetingsAPI.start.mockResolvedValue({ data: { moderator_url: url } });
    const tab = { opener: {}, location: { replace: vi.fn() }, close: vi.fn() };
    const open = vi.spyOn(window, 'open').mockReturnValue(tab);
    const wrapper = await mountRooms();

    await wrapper.get('[data-testid="meet-enter"]').trigger('click');
    await flushPromises();

    expect(open).toHaveBeenCalledWith('', '_blank');
    expect(JrcMeetingsAPI.start).toHaveBeenCalledWith('1', meeting.meeting_id);
    expect(tab.opener).toBeNull();
    expect(tab.location.replace).toHaveBeenCalledWith(url);
    expect(wrapper.text()).toContain(meeting.room_name);
  });
});
