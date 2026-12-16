import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, h } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import RecordingDetailsDialog from './RecordingDetailsDialog.vue';

vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key, locale: { value: 'pt_BR' } }),
}));
enableAutoUnmount(afterEach);
const openDialog = vi.fn();
beforeEach(() => openDialog.mockClear());
const Dialog = defineComponent({
  emits: ['close'],
  setup(_, { slots, expose, emit }) {
    expose({ open: openDialog, close: () => emit('close') });
    return () => h('section', slots.default?.());
  },
});
const item = {
  id: '15',
  unique_id: 'SYNTHETIC-owned-call',
  call_session_id: '27',
  external_number: 'SYNTHETIC number',
  extension: '1410',
  unit_name: 'SYNTHETIC unit',
  queue_name: 'SYNTHETIC queue',
  recording_state: 'requestable',
  recording_reference: 'PRIVATE-provider-reference-not-a-public-DTO',
};
const create = overrides =>
  mount(RecordingDetailsDialog, {
    props: {
      item,
      accountId: 1,
      authorizePlayback: vi.fn().mockResolvedValue(true),
      capabilities: { recordings_listen: true, recordings_download: false },
      ...overrides,
    },
    global: {
      stubs: {
        Dialog,
        CallRecordingPlayer: true,
        RecordingAccessHistory: true,
        RecordingTranscript: true,
        RecordingAnalysis: true,
        RecordingCallContext: true,
        QualityReviewHistory: true,
        QualityReviewDialog: {
          name: 'QualityReviewDialog',
          props: ['accountId', 'recording', 'formattedDuration'],
          emits: ['close', 'saved'],
          template: '<section />',
        },
        RecordingEndingActions: true,
        RecordingManualTasks: true,
        RecordingTicketAction: true,
        RecordingLinkedTickets: true,
        RecordingActionTimeline: true,
        RecordingInternalShare: true,
        RecordingTaskCreate: {
          name: 'RecordingTaskCreate',
          props: ['accountId', 'recordingId', 'authorityKey'],
          emits: ['close', 'changed'],
          template: '<span />',
        },
      },
    },
  });

describe('authorized native recording details popup', () => {
  it('shows internal sharing only for its independent capability and passes the exact selected call identity', async () => {
    const wrapper = create({
      capabilities: {
        recordings_view: true,
        recordings_listen: true,
        recordings_download: true,
        administer: true,
      },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingInternalShare' }).exists()
    ).toBe(false);
    await wrapper.setProps({
      capabilities: {
        recordings_view: true,
        recordings_share: true,
        recordings_listen: false,
        recordings_download: false,
      },
    });
    const share = wrapper.getComponent({ name: 'RecordingInternalShare' });
    expect(share.props()).toMatchObject({
      accountId: 1,
      recordingId: item.id,
      callSessionId: item.call_session_id,
      authorized: true,
    });
    share.vm.$emit('denied');
    expect(wrapper.emitted('access-denied')).toHaveLength(1);
    await wrapper.setProps({
      capabilities: { recordings_view: true, recordings_share: false },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingInternalShare' }).exists()
    ).toBe(false);
    expect(wrapper.emitted('playback')).toBeUndefined();
    expect(wrapper.emitted('download')).toBeUndefined();
  });

  it('connects a timed transcript to the existing media player only for the same authorized identity and audio bytes', async () => {
    const mediaHash = 'b'.repeat(64);
    const wrapper = create({ url: 'blob:synthetic', mediaHash });
    await wrapper.get('[data-recording-transcript-open]').trigger('click');
    const transcript = wrapper.getComponent({ name: 'RecordingTranscript' });
    const player = wrapper.getComponent({ name: 'CallRecordingPlayer' });
    expect(player.props()).toMatchObject({
      rewindLabel: 'JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.REWIND',
      forwardLabel: 'JRC_CONTACT_CENTER.RECORDINGS.TRANSCRIPT.FORWARD',
      canDownload: false,
    });
    expect(transcript.props()).toMatchObject({ mediaHash, currentTime: 0 });
    transcript.vm.$emit('seek', {
      accountId: '1',
      recordingId: item.id,
      callId: item.unique_id,
      audioHash: mediaHash,
      seconds: 12.5,
    });
    await flushPromises();
    expect(player.props('seekRequest')).toEqual({
      src: 'blob:synthetic',
      seconds: 12.5,
    });
    player.vm.$emit('positionChange', { src: 'blob:synthetic', seconds: 13 });
    await flushPromises();
    expect(transcript.props('currentTime')).toBe(13);
    expect(wrapper.emitted('playback')).toBeUndefined();
    expect(wrapper.emitted('download')).toBeUndefined();
  });

  it.each([
    { accountId: '2' },
    { recordingId: '99' },
    { callId: 'SYNTHETIC-other' },
    { audioHash: 'c'.repeat(64) },
    { seconds: -1 },
    { seconds: '12' },
  ])(
    'ignores transcript commands with changed identity or invalid time: %j',
    async mismatch => {
      const mediaHash = 'b'.repeat(64);
      const wrapper = create({ url: 'blob:synthetic', mediaHash });
      await wrapper.get('[data-recording-transcript-open]').trigger('click');
      wrapper.getComponent({ name: 'RecordingTranscript' }).vm.$emit('seek', {
        accountId: '1',
        recordingId: item.id,
        callId: item.unique_id,
        audioHash: mediaHash,
        seconds: 12,
        ...mismatch,
      });
      await flushPromises();
      expect(
        wrapper
          .getComponent({ name: 'CallRecordingPlayer' })
          .props('seekRequest')
      ).toBeNull();
    }
  );

  it('clears playback position and pending transcript commands when media changes, and ignores events from the old player', async () => {
    const mediaHash = 'b'.repeat(64);
    const wrapper = create({ url: 'blob:synthetic', mediaHash });
    await wrapper.get('[data-recording-transcript-open]').trigger('click');
    const oldPlayer = wrapper.getComponent({ name: 'CallRecordingPlayer' });
    oldPlayer.vm.$emit('positionChange', { src: 'blob:synthetic', seconds: 9 });
    await flushPromises();
    await wrapper.setProps({
      url: 'blob:replacement',
      mediaHash: 'c'.repeat(64),
    });
    const transcript = wrapper.getComponent({ name: 'RecordingTranscript' });
    expect(transcript.props('currentTime')).toBe(0);
    const currentPlayer = wrapper.getComponent({ name: 'CallRecordingPlayer' });
    currentPlayer.vm.$emit('positionChange', {
      src: 'blob:synthetic',
      seconds: 9,
    });
    await flushPromises();
    expect(transcript.props('currentTime')).toBe(0);
    expect(currentPlayer.props('seekRequest')).toBeNull();
    await wrapper.setProps({ capabilities: { recordings_listen: false } });
    expect(
      wrapper.findComponent({ name: 'RecordingTranscript' }).exists()
    ).toBe(false);
    expect(
      wrapper.findComponent({ name: 'CallRecordingPlayer' }).exists()
    ).toBe(false);
  });

  it('opens the consolidated native action timeline only with listening authority and passes the current scope', async () => {
    const wrapper = create({
      capabilities: { recordings_listen: true, audit: true },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingActionTimeline' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-audit-open]').trigger('click');
    expect(
      wrapper.getComponent({ name: 'RecordingActionTimeline' }).props()
    ).toMatchObject({
      accountId: 1,
      recordingId: item.id,
      callSessionId: item.call_session_id,
      callId: item.unique_id,
      revision: 0,
    });
    const timeline = wrapper.getComponent({ name: 'RecordingActionTimeline' });
    ['RecordingManualTasks', 'RecordingLinkedTickets'].forEach(name => {
      expect(
        wrapper
          .getComponent({ name })
          .element.compareDocumentPosition(timeline.element)
      ).toBe(Node.DOCUMENT_POSITION_FOLLOWING);
    });
    await wrapper.setProps({
      capabilities: { recordings_listen: false, audit: true },
    });
    await wrapper.get('[data-recording-audit-open]').trigger('click');
    expect(
      wrapper.findComponent({ name: 'RecordingActionTimeline' }).exists()
    ).toBe(false);
  });

  it('reuses native ending controls only explicitly and removes them when listening or operation authority is withdrawn', async () => {
    const wrapper = create({
      capabilities: { recordings_listen: true, operate: true, audit: false },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingEndingActions' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-actions-open]').trigger('click');
    expect(
      wrapper.getComponent({ name: 'RecordingEndingActions' }).props()
    ).toMatchObject({
      accountId: 1,
      recordingId: item.id,
      callSessionId: item.call_session_id,
      callId: item.unique_id,
    });
    await wrapper.setProps({
      capabilities: { recordings_listen: true, operate: false, audit: false },
    });
    expect(wrapper.find('[data-recording-actions-open]').exists()).toBe(false);
    expect(
      wrapper.findComponent({ name: 'RecordingEndingActions' }).exists()
    ).toBe(false);
    await wrapper.setProps({
      capabilities: { recordings_listen: false, operate: true, audit: true },
    });
    expect(wrapper.find('[data-recording-actions-open]').exists()).toBe(false);
    expect(wrapper.emitted('playback')).toBeUndefined();
  });
  it('shows existing authorized metadata and honest storage limits without fetching or exposing a provider reference', async () => {
    const startedAt = '2026-11-26T12:00:00Z';
    const wrapper = create({
      item: {
        ...item,
        started_at: startedAt,
        attendant: { id: '42', name: 'SYNTHETIC native last attendant' },
      },
      formattedDuration: '00:00',
      timezone: 'America/Sao_Paulo',
    });
    expect(wrapper.text()).toContain(item.unique_id);
    expect(wrapper.text()).toContain(item.call_session_id);
    expect(wrapper.text()).toContain(item.unit_name);
    expect(wrapper.text()).toContain('00:00');
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER.RECORDINGS.STORAGE_NOT_CONFIRMED'
    );
    expect(wrapper.text()).not.toContain(item.recording_reference);
    const identity = wrapper.get('[data-recording-identity]');
    expect(wrapper.getComponent(Dialog).attributes('width')).toBe('5xl');
    expect(identity.findAll('dt')).toHaveLength(7);
    expect(
      identity.get('[data-recording-identity-field="ATTENDANT"] dd').text()
    ).toBe('SYNTHETIC native last attendant');
    expect(identity.attributes('data-account-id')).toBe('1');
    expect(identity.attributes('data-recording-id')).toBe(item.id);
    expect(identity.attributes('data-call-id')).toBe(item.unique_id);
    expect(identity.text()).toContain(item.queue_name);
    expect(identity.text()).toContain(item.extension);
    expect(identity.text()).toContain('00:00');
    expect(identity.text()).toContain('26/11/2026');
    expect(identity.text()).toContain('09:00');
    expect(identity.text()).not.toContain(startedAt);
    expect(wrapper.text()).toContain(startedAt);
    await wrapper.get('[data-recording-transcript-open]').trigger('click');
    expect(identity.text()).toContain(item.unique_id);
    expect(identity.text()).not.toContain(item.recording_reference);
    await wrapper.setProps({
      item: {
        ...item,
        id: '16',
        unique_id: 'SYNTHETIC-next-call',
        queue_name: null,
        started_at: startedAt,
      },
      timezone: 'UNKNOWN_NATIVE_ZONE',
    });
    expect(identity.attributes('data-recording-id')).toBe('16');
    expect(identity.text()).toContain('SYNTHETIC-next-call');
    expect(identity.text()).not.toContain(item.unique_id);
    expect(identity.text()).not.toContain('SYNTHETIC native last attendant');
    expect(
      identity.get('[data-recording-identity-field="ATTENDANT"] dd').text()
    ).toBe('JRC_CONTACT_CENTER.RECORDINGS.NO_MEASUREMENT');
    expect(identity.text()).toContain(startedAt);
    expect(identity.text()).toContain(
      'JRC_CONTACT_CENTER.RECORDINGS.NO_MEASUREMENT'
    );
    expect(wrapper.emitted('playback')).toBeUndefined();
    expect(wrapper.emitted('download')).toBeUndefined();
  });

  it('keeps listen and download independent and emits a media request only after an explicit click', async () => {
    const wrapper = create();
    expect(wrapper.find('[data-recording-download]').exists()).toBe(false);
    await wrapper.get('[data-recording-listen]').trigger('click');
    expect(wrapper.emitted('playback')).toHaveLength(1);
    await wrapper.setProps({
      capabilities: { recordings_listen: false, recordings_download: true },
      url: 'blob:withdrawn',
    });
    expect(wrapper.find('[data-recording-listen]').exists()).toBe(false);
    expect(
      wrapper.findComponent({ name: 'CallRecordingPlayer' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-download]').trigger('click');
    expect(wrapper.emitted('download')).toHaveLength(1);
  });

  it('preserves a safe close path and specific failure while disabling unavailable media', async () => {
    const wrapper = create({
      item: { ...item, recording_state: 'mapping_pending' },
      error: 'MEDIA_ERROR',
    });
    expect(wrapper.get('[role="alert"]').text()).toBe(
      'JRC_CONTACT_CENTER.RECORDINGS.MEDIA_ERROR'
    );
    expect(wrapper.get('[data-recording-listen]').element.disabled).toBe(true);
    await wrapper.get('[data-recording-listen]').trigger('click');
    expect(wrapper.emitted('playback')).toBeUndefined();
    await wrapper.get('[data-recording-close]').trigger('click');
    expect(wrapper.emitted('close')).toHaveLength(1);
  });
  it('requires explicit audit authority and an explicit click, and withdraws the history when authority changes', async () => {
    const wrapper = create({
      capabilities: { recordings_listen: true, audit: false },
    });
    expect(wrapper.find('[data-recording-audit-open]').exists()).toBe(false);
    await wrapper.setProps({
      capabilities: { recordings_listen: true, audit: true },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingAccessHistory' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-audit-open]').trigger('click');
    const history = wrapper.getComponent({ name: 'RecordingAccessHistory' });
    expect(history.props('accountId')).toBe(1);
    expect(history.props('recordingId')).toBe(item.id);
    await wrapper.setProps({
      capabilities: { recordings_listen: true, audit: false },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingAccessHistory' }).exists()
    ).toBe(false);
    await wrapper.setProps({
      capabilities: { recordings_listen: true, audit: true },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingAccessHistory' }).exists()
    ).toBe(false);
  });

  it('opens original transcript only explicitly and removes it on permission or recording changes without coupling audio failures', async () => {
    const wrapper = create({ error: 'MEDIA_ERROR' });
    expect(
      wrapper.findComponent({ name: 'RecordingTranscript' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-transcript-open]').trigger('click');
    expect(
      wrapper.getComponent({ name: 'RecordingTranscript' }).props()
    ).toMatchObject({
      accountId: 1,
      recordingId: item.id,
      callId: item.unique_id,
    });
    expect(wrapper.get('[role="alert"]').text()).toContain('MEDIA_ERROR');
    await wrapper.setProps({ capabilities: { recordings_listen: false } });
    expect(
      wrapper.findComponent({ name: 'RecordingTranscript' }).exists()
    ).toBe(false);
    await wrapper.setProps({ capabilities: { recordings_listen: true } });
    expect(
      wrapper.findComponent({ name: 'RecordingTranscript' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-transcript-open]').trigger('click');
    await wrapper.setProps({
      item: { ...item, id: '16', unique_id: 'SYNTHETIC-other' },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingTranscript' }).exists()
    ).toBe(false);
    expect(wrapper.emitted('playback')).toBeUndefined();
  });

  it('opens native call context only explicitly and clears it on recording or listening-authority change', async () => {
    const wrapper = create({
      capabilities: { recordings_listen: true, operate: true },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingCallContext' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-context-open]').trigger('click');
    expect(
      wrapper.getComponent({ name: 'RecordingCallContext' }).props()
    ).toMatchObject({
      accountId: 1,
      callSessionId: item.call_session_id,
      callId: item.unique_id,
      operationalContextAllowed: true,
      analysisContextAllowed: true,
    });
    await wrapper.setProps({
      capabilities: { recordings_listen: true, operate: false },
    });
    expect(
      wrapper
        .getComponent({ name: 'RecordingCallContext' })
        .props('operationalContextAllowed')
    ).toBe(false);
    await wrapper.setProps({ item: { ...item, id: '16' } });
    expect(
      wrapper.findComponent({ name: 'RecordingCallContext' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-context-open]').trigger('click');
    await wrapper.setProps({ capabilities: { recordings_listen: false } });
    expect(
      wrapper.findComponent({ name: 'RecordingCallContext' }).exists()
    ).toBe(false);
    expect(wrapper.emitted('playback')).toBeUndefined();
  });

  it('opens revision history independently of provider analysis, review writes or audit administration and clears it on withdrawal', async () => {
    const wrapper = create({
      error: 'MEDIA_ERROR',
      capabilities: {
        recordings_listen: true,
        quality_review: false,
        audit: false,
      },
    });
    expect(
      wrapper.findComponent({ name: 'QualityReviewHistory' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-quality-history-open]').trigger('click');
    expect(
      wrapper.getComponent({ name: 'QualityReviewHistory' }).props()
    ).toMatchObject({ accountId: 1, recordingId: item.id });
    expect(wrapper.get('[role="alert"]').text()).toContain('MEDIA_ERROR');
    await wrapper.setProps({ item: { ...item, id: '16' } });
    expect(
      wrapper.findComponent({ name: 'QualityReviewHistory' }).exists()
    ).toBe(false);
    await wrapper.get('[data-recording-quality-history-open]').trigger('click');
    await wrapper.setProps({ capabilities: { recordings_listen: false } });
    expect(
      wrapper.findComponent({ name: 'QualityReviewHistory' }).exists()
    ).toBe(false);
    expect(wrapper.emitted('playback')).toBeUndefined();
  });

  it('groups the five authorized Word panels without resetting the existing shared media player', async () => {
    const wrapper = create({
      url: 'blob:owned',
      capabilities: { recordings_listen: true, operate: true, audit: true },
    });
    const player = wrapper.getComponent({ name: 'CallRecordingPlayer' }).vm;
    expect(wrapper.findAll('[role="tab"]')).toHaveLength(5);
    expect(
      wrapper.get('[data-recording-audio-open]').attributes('aria-selected')
    ).toBe('true');
    await wrapper.get('[data-recording-analysis-open]').trigger('click');
    expect(
      wrapper.getComponent({ name: 'RecordingAnalysis' }).props()
    ).toMatchObject({ accountId: 1, recordingId: item.id });
    expect(
      wrapper.get('[data-recording-analysis-open]').attributes('aria-selected')
    ).toBe('true');
    expect(wrapper.getComponent({ name: 'CallRecordingPlayer' }).vm).toBe(
      player
    );
    await wrapper.get('[data-recording-context-open]').trigger('click');
    expect(
      wrapper.getComponent({ name: 'RecordingCallContext' }).props('callId')
    ).toBe(item.unique_id);
    await wrapper.get('[data-recording-actions-open]').trigger('click');
    expect(
      wrapper
        .getComponent({ name: 'RecordingEndingActions' })
        .props('recordingId')
    ).toBe(item.id);
    expect(
      wrapper
        .getComponent({ name: 'QualityReviewHistory' })
        .props('recordingId')
    ).toBe(item.id);
    expect(wrapper.emitted('playback')).toBeUndefined();
    expect(wrapper.emitted('download')).toBeUndefined();
  });

  it('supports bounded keyboard navigation and removes original analysis on identity or listening-authority withdrawal', async () => {
    const wrapper = create();
    await wrapper
      .get('[data-recording-tabs]')
      .trigger('keydown', { key: 'Home' });
    expect(
      wrapper.get('[data-recording-analysis-open]').attributes('aria-selected')
    ).toBe('true');
    await wrapper
      .get('[data-recording-tabs]')
      .trigger('keydown', { key: 'ArrowRight' });
    expect(
      wrapper
        .get('[data-recording-transcript-open]')
        .attributes('aria-selected')
    ).toBe('true');
    await wrapper
      .get('[data-recording-tabs]')
      .trigger('keydown', { key: 'End' });
    expect(
      wrapper
        .get('[data-recording-quality-history-open]')
        .attributes('aria-selected')
    ).toBe('true');
    await wrapper.get('[data-recording-analysis-open]').trigger('click');
    await wrapper.setProps({ item: { ...item, id: '16' } });
    expect(wrapper.findComponent({ name: 'RecordingAnalysis' }).exists()).toBe(
      false
    );
    expect(
      wrapper.get('[data-recording-audio-open]').attributes('aria-selected')
    ).toBe('true');
    await wrapper.get('[data-recording-analysis-open]').trigger('click');
    await wrapper.setProps({
      capabilities: { recordings_listen: false, audit: false },
    });
    expect(wrapper.findComponent({ name: 'RecordingAnalysis' }).exists()).toBe(
      false
    );
    expect(wrapper.findAll('[role="tab"]')).toHaveLength(1);
    expect(wrapper.find('[data-recording-analysis-open]').exists()).toBe(false);
    await wrapper.setProps({
      capabilities: { recordings_listen: false, audit: true },
    });
    await wrapper.get('[data-recording-audit-open]').trigger('click');
    expect(
      wrapper.get('[data-recording-audit-open]').attributes('aria-selected')
    ).toBe('true');
    await wrapper.setProps({
      capabilities: { recordings_listen: false, audit: false },
    });
    expect(
      wrapper.get('[data-recording-audio-open]').attributes('aria-selected')
    ).toBe('true');
    expect(wrapper.findAll('[role="tab"]')).toHaveLength(1);
  });
  it('suspends the original dialog for the native Task editor and returns to the same recording on explicit Cancel', async () => {
    const wrapper = create({
      capabilities: { recordings_listen: true, operate: true },
    });
    expect(openDialog).toHaveBeenCalledTimes(1);
    await wrapper.get('[data-recording-actions-open]').trigger('click');
    wrapper.getComponent({ name: 'RecordingManualTasks' }).vm.$emit('create');
    await flushPromises();
    expect(wrapper.emitted('close')).toBeUndefined();
    const creator = wrapper.getComponent({ name: 'RecordingTaskCreate' });
    expect(creator.props()).toMatchObject({
      accountId: 1,
      recordingId: item.id,
    });
    creator.vm.$emit('close');
    await flushPromises();
    expect(openDialog).toHaveBeenCalledTimes(2);
    expect(
      wrapper.getComponent({ name: 'RecordingManualTasks' }).props('revision')
    ).toBe(1);
    expect(
      wrapper
        .getComponent({ name: 'RecordingManualTasks' })
        .props('recordingId')
    ).toBe(item.id);
    expect(wrapper.emitted('close')).toBeUndefined();
    expect(wrapper.emitted('playback')).toBeUndefined();
  });

  it('refreshes linked Tasks exactly once on return after create and retains the same source history', async () => {
    const wrapper = create({
      capabilities: { recordings_listen: true, operate: true },
    });
    await wrapper.get('[data-recording-actions-open]').trigger('click');
    const tasks = wrapper.getComponent({ name: 'RecordingManualTasks' });
    expect(tasks.props('revision')).toBe(0);
    tasks.vm.$emit('create');
    await flushPromises();
    const creator = wrapper.getComponent({ name: 'RecordingTaskCreate' });
    creator.vm.$emit('changed');
    await flushPromises();
    expect(tasks.props('revision')).toBe(0);
    creator.vm.$emit('close');
    await flushPromises();
    expect(tasks.props('revision')).toBe(1);
    expect(tasks.props('recordingId')).toBe(item.id);
    expect(openDialog).toHaveBeenCalledTimes(2);
    expect(wrapper.emitted('close')).toBeUndefined();
    expect(wrapper.emitted('playback')).toBeUndefined();
  });

  it('refreshes the current human revision history only on an acknowledged save, preserving linked Tasks and playback', async () => {
    const wrapper = create({
      url: 'blob:owned',
      capabilities: { recordings_listen: true, operate: true },
    });
    await wrapper.get('[data-recording-actions-open]').trigger('click');
    const history = wrapper.getComponent({ name: 'QualityReviewHistory' }).vm;
    const tasks = wrapper.getComponent({ name: 'RecordingManualTasks' }).vm;
    const player = wrapper.getComponent({ name: 'CallRecordingPlayer' }).vm;
    await wrapper.get('[data-recording-quality-open]').trigger('click');
    const review = wrapper.getComponent({ name: 'QualityReviewDialog' });
    review.vm.$emit('close');
    await flushPromises();
    expect(wrapper.getComponent({ name: 'QualityReviewHistory' }).vm).toBe(
      history
    );
    await wrapper.get('[data-recording-quality-open]').trigger('click');
    wrapper.getComponent({ name: 'QualityReviewDialog' }).vm.$emit('saved');
    await flushPromises();
    expect(wrapper.getComponent({ name: 'QualityReviewHistory' }).vm).not.toBe(
      history
    );
    expect(wrapper.getComponent({ name: 'RecordingManualTasks' }).vm).toBe(
      tasks
    );
    expect(wrapper.getComponent({ name: 'CallRecordingPlayer' }).vm).toBe(
      player
    );
    expect(wrapper.emitted('playback')).toBeUndefined();
    expect(wrapper.emitted('close')).toBeUndefined();
  });

  it('reloads current original/human analysis after save without remounting the media player', async () => {
    const wrapper = create({ url: 'blob:owned' });
    await wrapper.get('[data-recording-analysis-open]').trigger('click');
    const analysis = wrapper.getComponent({ name: 'RecordingAnalysis' }).vm;
    const player = wrapper.getComponent({ name: 'CallRecordingPlayer' }).vm;
    await wrapper.get('[data-recording-quality-open]').trigger('click');
    wrapper.getComponent({ name: 'QualityReviewDialog' }).vm.$emit('saved');
    await flushPromises();
    expect(wrapper.getComponent({ name: 'RecordingAnalysis' }).vm).not.toBe(
      analysis
    );
    expect(wrapper.getComponent({ name: 'CallRecordingPlayer' }).vm).toBe(
      player
    );
    expect(
      wrapper.get('[data-recording-analysis-open]').attributes('aria-selected')
    ).toBe('true');
    expect(wrapper.emitted('playback')).toBeUndefined();
    expect(wrapper.emitted('download')).toBeUndefined();
  });

  it('removes the native Task creator immediately when source listening authority is withdrawn', async () => {
    const wrapper = create({
      capabilities: { recordings_listen: true, operate: true },
    });
    await wrapper.get('[data-recording-actions-open]').trigger('click');
    wrapper.getComponent({ name: 'RecordingManualTasks' }).vm.$emit('create');
    await flushPromises();
    expect(
      wrapper.findComponent({ name: 'RecordingTaskCreate' }).exists()
    ).toBe(true);
    await wrapper.setProps({
      capabilities: { recordings_listen: false, operate: false },
    });
    expect(
      wrapper.findComponent({ name: 'RecordingTaskCreate' }).exists()
    ).toBe(false);
    expect(
      wrapper.findComponent({ name: 'RecordingManualTasks' }).exists()
    ).toBe(false);
    expect(openDialog).toHaveBeenCalledTimes(1);
    expect(wrapper.emitted('playback')).toBeUndefined();
  });

  it('discards the prior-source Task creator on a recording identity change without emitting a write or reopening its old source', async () => {
    const wrapper = create({
      capabilities: { recordings_listen: true, operate: true },
    });
    await wrapper.get('[data-recording-actions-open]').trigger('click');
    wrapper.getComponent({ name: 'RecordingManualTasks' }).vm.$emit('create');
    await flushPromises();
    await wrapper.setProps({ item: { ...item, id: '16' } });
    expect(
      wrapper.findComponent({ name: 'RecordingTaskCreate' }).exists()
    ).toBe(false);
    expect(
      wrapper.findComponent({ name: 'RecordingManualTasks' }).exists()
    ).toBe(false);
    expect(wrapper.emitted('close')).toBeUndefined();
    expect(openDialog).toHaveBeenCalledTimes(1);
  });
});

it('offers the native Ticket form from the recording task tab only with operational and listening authority', async () => {
  const wrapper = create({
    capabilities: { recordings_listen: true, operate: true },
  });
  expect(
    wrapper.findComponent({ name: 'RecordingTicketAction' }).exists()
  ).toBe(false);
  await wrapper.get('[data-recording-actions-open]').trigger('click');
  expect(
    wrapper.getComponent({ name: 'RecordingTicketAction' }).props()
  ).toMatchObject({
    accountId: 1,
    recordingId: item.id,
    callSessionId: item.call_session_id,
    callId: item.unique_id,
    enabled: true,
  });
  await wrapper.setProps({
    capabilities: { recordings_listen: true, operate: false },
  });
  expect(
    wrapper.findComponent({ name: 'RecordingTicketAction' }).exists()
  ).toBe(false);
});

it('mounts only the native linked Ticket reader for a listener without granting create or destination view', async () => {
  const wrapper = create({
    capabilities: { recordings_listen: true, operate: false, audit: false },
  });
  await wrapper.get('#recording-1-15-tab-actions').trigger('click');
  expect(
    wrapper.findComponent({ name: 'RecordingTicketAction' }).exists()
  ).toBe(false);
  expect(
    wrapper.getComponent({ name: 'RecordingLinkedTickets' }).props()
  ).toMatchObject({
    accountId: 1,
    recordingId: item.id,
    callSessionId: item.call_session_id,
    callId: item.unique_id,
  });
  await wrapper.setProps({
    capabilities: { recordings_listen: false, operate: false, audit: false },
  });
  expect(
    wrapper.findComponent({ name: 'RecordingLinkedTickets' }).exists()
  ).toBe(false);
});
