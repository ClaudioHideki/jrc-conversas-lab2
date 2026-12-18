import { afterEach, describe, expect, it, vi } from 'vitest';
import { flushPromises, mount, enableAutoUnmount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import RecordingTranscript from './RecordingTranscript.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { recordingTranscript: vi.fn() },
}));
enableAutoUnmount(afterEach);
afterEach(() => vi.clearAllMocks());
const payload = (overrides = {}) => ({
  account_id: '1',
  recording_id: '15',
  call_session_id: '27',
  call_id: 'SYNTHETIC-call',
  source_sha256: 'a'.repeat(64),
  text: 'SYNTHETIC original\nCliente: Entrega pendente',
  segments: [],
  temporal_alignment: 'not_supplied_by_native_source',
  ...overrides,
});
const create = (props = {}) =>
  mount(RecordingTranscript, {
    props: {
      accountId: 1,
      recordingId: 15,
      callId: 'SYNTHETIC-call',
      ...props,
    },
  });

describe('authorized original transcript without invented timing', () => {
  it('shows immutable original text and the explicit timing limitation without an audio or inference request', async () => {
    API.recordingTranscript.mockResolvedValue({ data: payload() });
    const wrapper = create();
    await flushPromises();
    expect(API.recordingTranscript).toHaveBeenCalledTimes(1);
    expect(API.recordingTranscript).toHaveBeenCalledWith('1', '15');
    expect(wrapper.get('[data-transcript-text]').text()).toContain(
      'Entrega pendente'
    );
    expect(wrapper.get('[data-transcript-timing-limit]').text()).toContain(
      'NO_TIMESTAMPS'
    );
    expect(wrapper.get('[data-transcript-source]').text()).toContain(
      'a'.repeat(64)
    );
    expect(wrapper.find('audio').exists()).toBe(false);
    expect(wrapper.emitted('playback')).toBeUndefined();
  });

  it('searches actual text locally, restores the complete original and never labels matches as measured segments', async () => {
    API.recordingTranscript.mockResolvedValue({ data: payload() });
    const wrapper = create();
    await flushPromises();
    await wrapper.get('[data-transcript-search]').setValue('ENTREGA');
    expect(wrapper.findAll('[data-transcript-block]')).toHaveLength(1);
    expect(wrapper.get('[data-transcript-block]').text()).toBe(
      'Cliente: Entrega pendente'
    );
    await wrapper.get('[data-transcript-search]').setValue('absent');
    expect(wrapper.find('[data-transcript-no-matches]').exists()).toBe(true);
    await wrapper.get('[data-transcript-search]').setValue('');
    expect(wrapper.get('[data-transcript-text]').text()).toContain(
      'SYNTHETIC original'
    );
    expect(API.recordingTranscript).toHaveBeenCalledTimes(1);
  });

  it('renders markup as literal text and never executes source HTML', async () => {
    API.recordingTranscript.mockResolvedValue({
      data: payload({ text: '<img src=x onerror=alert(1)>SYNTHETIC' }),
    });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.find('img').exists()).toBe(false);
    expect(wrapper.get('[data-transcript-text]').text()).toContain(
      '<img src=x onerror=alert(1)>'
    );
  });

  it('reports absent original text without creating dialogue, timestamps or sentiment values', async () => {
    API.recordingTranscript.mockResolvedValue({
      data: payload({ text: null }),
    });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.find('[data-transcript-empty]').exists()).toBe(true);
    expect(wrapper.find('[data-transcript-search]').exists()).toBe(false);
    expect(wrapper.find('[data-transcript-text]').exists()).toBe(false);
  });

  it('ignores a late response after a rapid account and conversation change', async () => {
    let complete;
    API.recordingTranscript.mockReturnValueOnce(
      new Promise(resolve => {
        complete = resolve;
      })
    );
    const wrapper = create();
    API.recordingTranscript.mockResolvedValueOnce({
      data: payload({
        account_id: '2',
        recording_id: '22',
        call_id: 'SYNTHETIC-other',
        text: 'AUTHORIZED second',
      }),
    });
    await wrapper.setProps({
      accountId: 2,
      recordingId: 22,
      callId: 'SYNTHETIC-other',
    });
    await flushPromises();
    complete({ data: payload({ text: 'STALE first private text' }) });
    await flushPromises();
    expect(wrapper.text()).toContain('AUTHORIZED second');
    expect(wrapper.text()).not.toContain('STALE first private text');
  });

  it.each([
    { account_id: '2' },
    { recording_id: '99' },
    { call_id: 'foreign' },
  ])(
    'rejects a mismatched native identity despite successful HTTP: %j',
    async mismatch => {
      API.recordingTranscript.mockResolvedValueOnce({
        data: payload({ ...mismatch, text: 'FORBIDDEN text' }),
      });
      const wrapper = create();
      await flushPromises();
      expect(wrapper.get('[role=alert]').text()).toContain('ERROR');
      expect(wrapper.text()).not.toContain('FORBIDDEN text');
    }
  );

  it('clears private text on denied reload and permits recovery only through an explicit retry', async () => {
    API.recordingTranscript.mockRejectedValueOnce({
      response: { status: 401 },
    });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[role=alert]').text()).toContain('DENIED');
    expect(wrapper.find('[data-transcript-text]').exists()).toBe(false);
    API.recordingTranscript.mockResolvedValueOnce({ data: payload() });
    await wrapper.get('[data-transcript-retry]').trigger('click');
    await flushPromises();
    expect(wrapper.find('[role=alert]').exists()).toBe(false);
    expect(wrapper.get('[data-transcript-text]').text()).toContain(
      'SYNTHETIC original'
    );
  });

  it('keeps source failure explicit, with no automatic retry, media command or partial text', async () => {
    API.recordingTranscript.mockRejectedValueOnce({
      response: { status: 503 },
    });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[role=alert]').text()).toContain('UNAVAILABLE');
    expect(API.recordingTranscript).toHaveBeenCalledTimes(1);
    expect(wrapper.find('[data-transcript-text]').exists()).toBe(false);
    expect(wrapper.emitted()).not.toHaveProperty('playback');
    API.recordingTranscript.mockRejectedValueOnce({
      response: {
        status: 422,
        data: { error: 'quality_analysis_not_available' },
      },
    });
    await wrapper.get('[data-transcript-retry]').trigger('click');
    await flushPromises();
    expect(
      wrapper.get('[data-analysis-state="NO_ANALYSIS"]').attributes('role')
    ).toBe('status');
    expect(API.recordingTranscript).toHaveBeenCalledTimes(2);
    expect(wrapper.find('[data-transcript-text]').exists()).toBe(false);
    expect(wrapper.emitted()).not.toHaveProperty('playback');
    API.recordingTranscript.mockResolvedValueOnce({ data: payload() });
    await wrapper.get('[data-transcript-retry]').trigger('click');
    await flushPromises();
    expect(API.recordingTranscript).toHaveBeenCalledTimes(3);
    expect(wrapper.find('[role=alert]').exists()).toBe(false);
    expect(wrapper.emitted()).not.toHaveProperty('playback');
    expect(wrapper.get('[data-transcript-text]').text()).toContain(
      'SYNTHETIC original'
    );
  });
});

const timedPayload = () =>
  payload({
    text: 'Agente: SYNTHETIC abertura\nCliente: Entrega pendente',
    temporal_alignment: 'native_source_timestamps',
    timing_schema_version: 1,
    duration_seconds: 16,
    audio_sha256: 'b'.repeat(64),
    segments: [
      {
        id: 'seg_001',
        start: 0,
        end: 3.5,
        text: 'SYNTHETIC abertura',
        speaker: 'Agente',
      },
      {
        id: 'seg_002',
        start: 5.2,
        end: 15,
        text: 'Entrega pendente',
        speaker: 'Cliente',
      },
    ],
  });

const estimatedPayload = () => {
  const data = timedPayload();
  return {
    ...data,
    segment_sentiment_status: 'provided',
    segment_sentiments: [
      { segment_id: 'seg_001', sentiment: 'negativo', confidence: 'media' },
      { segment_id: 'seg_002', sentiment: 'critico', confidence: 'baixa' },
    ],
    segment_sentiment_source: {
      schema_version: 1,
      origin: 'analysis_of_transcript_segments',
      call_id: data.call_id,
      audio_sha256: data.audio_sha256,
      text_sha256: 'd'.repeat(64),
      timing_sha256: 'e'.repeat(64),
      model: 'synthetic-actual-model',
    },
  };
};

describe('source-bound textual sentiment estimates, independent of quality and human review', () => {
  it('distinguishes negative from critical on the real timed graph and exposes qualitative confidence without starting playback', async () => {
    const data = estimatedPayload();
    API.recordingTranscript.mockResolvedValue({ data });
    const wrapper = create({ mediaHash: data.audio_sha256 });
    await flushPromises();
    const points = wrapper.findAll('[data-transcript-timeline-point]');
    expect(
      points.map(point => point.attributes('data-segment-sentiment'))
    ).toEqual(['negativo', 'critico']);
    expect(
      points.map(point => point.attributes('data-segment-confidence'))
    ).toEqual(['media', 'baixa']);
    expect(points[0].get('rect').classes()).toContain('fill-n-amber-9');
    expect(points[1].get('rect').classes()).toContain('fill-n-ruby-9');
    expect(wrapper.findAll('[data-segment-estimate]')).toHaveLength(2);
    expect(wrapper.findAll('[data-transcript-segment]')[1].text()).toContain(
      '00:05 – 00:15'
    );
    expect(wrapper.get('[data-transcript-timeline-limit]').text()).toContain(
      'ESTIMATE_LIMIT'
    );
    expect(wrapper.emitted('seek')).toBeUndefined();
    await points[1].trigger('keydown', { key: 'Enter' });
    expect(wrapper.emitted('seek')[0][0].seconds).toBe(5.2);
    expect(wrapper.get('[data-transcript-original]').text()).toBe(data.text);
  });

  it('preserves unknown model and unidentified sentiment without inventing confidence from a quality score', async () => {
    const data = estimatedPayload();
    data.segment_sentiment_source.model = null;
    data.segment_sentiments[0].sentiment = 'nao_identificado';
    API.recordingTranscript.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    expect(
      wrapper
        .get('[data-transcript-timeline-point]')
        .attributes('data-segment-sentiment')
    ).toBe('nao_identificado');
    expect(
      wrapper.get('[data-transcript-timeline-point]').get('rect').classes()
    ).toContain('fill-n-slate-7');
    expect(wrapper.find('[role=alert]').exists()).toBe(false);
  });

  it.each([
    data => {
      data.segment_sentiment_source.call_id = 'foreign';
    },
    data => {
      data.segment_sentiment_source.audio_sha256 = 'f'.repeat(64);
    },
    data => {
      data.segment_sentiment_source.schema_version = 2;
    },
    data => {
      data.segment_sentiment_source.model = false;
    },
    data => {
      data.segment_sentiments[0].confidence = 0.9;
    },
    data => {
      data.segment_sentiments[0].sentiment = 'made-up';
    },
    data => {
      data.segment_sentiments[1].segment_id = 'seg_001';
    },
    data => {
      data.segment_sentiments[1].segment_id = 'foreign';
    },
  ])(
    'rejects malformed or cross-source classifications without displaying private partial text (%#)',
    async damage => {
      const data = estimatedPayload();
      damage(data);
      API.recordingTranscript.mockResolvedValue({ data });
      const wrapper = create();
      await flushPromises();
      expect(wrapper.get('[role=alert]').text()).toContain('ERROR');
      expect(wrapper.find('[data-transcript-text]').exists()).toBe(false);
      expect(wrapper.find('[data-segment-sentiment]').exists()).toBe(false);
    }
  );

  it('preserves timed playback with explicit unavailable estimates instead of copying the aggregate classification', async () => {
    const data = timedPayload();
    data.segment_sentiment_status = 'invalid_provider_result';
    data.segment_sentiments = [];
    API.recordingTranscript.mockResolvedValue({ data });
    const wrapper = create({ mediaHash: data.audio_sha256 });
    await flushPromises();
    expect(wrapper.findAll('[data-transcript-timeline-point]')).toHaveLength(2);
    expect(wrapper.get('[data-transcript-timeline-limit]').text()).toContain(
      'TIMELINE_LIMIT'
    );
    expect(wrapper.find('[data-segment-sentiment]').exists()).toBe(false);
  });

  it('removes estimates on a denied selection change and ignores a late response from the former call', async () => {
    let complete;
    API.recordingTranscript.mockReturnValueOnce(
      new Promise(resolve => {
        complete = resolve;
      })
    );
    const wrapper = create();
    API.recordingTranscript.mockRejectedValueOnce({
      response: { status: 403 },
    });
    await wrapper.setProps({
      accountId: 2,
      recordingId: 22,
      callId: 'SYNTHETIC-other',
    });
    await flushPromises();
    complete({ data: estimatedPayload() });
    await flushPromises();
    expect(wrapper.get('[role=alert]').text()).toContain('DENIED');
    expect(wrapper.find('[data-segment-sentiment]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain('Entrega pendente');
  });
});

describe('transcript timing from the authorized native source', () => {
  it('positions real timeline intervals only after the exact audio is bound and keeps sentiment absence explicit', async () => {
    const data = timedPayload();
    API.recordingTranscript.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    const points = wrapper.findAll('[data-transcript-timeline-point]');
    expect(points).toHaveLength(2);
    expect(Number(points[1].get('rect').attributes('x'))).toBeCloseTo(325);
    expect(Number(points[1].get('rect').attributes('width'))).toBeCloseTo(
      612.5
    );
    expect(wrapper.get('[data-transcript-timeline-limit]').text()).toContain(
      'TIMELINE_LIMIT'
    );
    await points[1].trigger('click');
    await points[1].trigger('keydown', { key: 'Enter' });
    expect(wrapper.emitted('seek')).toBeUndefined();
    expect(points[1].attributes('aria-disabled')).toBe('true');
    await wrapper.setProps({ mediaHash: data.audio_sha256, currentTime: 10 });
    expect(points[1].attributes('aria-pressed')).toBe('true');
    await points[1].trigger('keydown', { key: 'Enter' });
    expect(wrapper.emitted('seek')).toEqual([
      [
        {
          accountId: '1',
          recordingId: '15',
          callId: 'SYNTHETIC-call',
          audioHash: data.audio_sha256,
          seconds: 5.2,
        },
      ],
    ]);
    await points[0].trigger('keydown', { key: ' ', code: 'Space' });
    expect(wrapper.emitted('seek')[1][0].seconds).toBe(0);
    expect(API.recordingTranscript).toHaveBeenCalledTimes(1);
    expect(wrapper.find('audio').exists()).toBe(false);
    await wrapper.setProps({ mediaHash: 'c'.repeat(64) });
    await points[1].trigger('click');
    expect(wrapper.emitted('seek')).toHaveLength(2);
    expect(points[1].attributes('aria-disabled')).toBe('true');
  });

  it('never manufactures timeline points without timing and removes the old timeline after a denied account change', async () => {
    API.recordingTranscript.mockResolvedValueOnce({ data: payload() });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.find('[data-transcript-timeline]').exists()).toBe(false);
    const data = timedPayload();
    API.recordingTranscript.mockResolvedValueOnce({ data });
    await wrapper.setProps({ recordingId: '16' });
    await flushPromises();
    expect(wrapper.find('[data-transcript-timeline]').exists()).toBe(false);
    API.recordingTranscript.mockResolvedValueOnce({ data });
    await wrapper.setProps({ recordingId: '15' });
    await flushPromises();
    expect(wrapper.find('[data-transcript-timeline]').exists()).toBe(true);
    API.recordingTranscript.mockRejectedValueOnce({
      response: { status: 403 },
    });
    await wrapper.setProps({ accountId: '2' });
    await flushPromises();
    expect(wrapper.find('[data-transcript-timeline]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain('Entrega pendente');
    expect(wrapper.emitted('seek')).toBeUndefined();
    expect(wrapper.get('[role=alert]').text()).toContain('DENIED');
  });

  it('preserves the full diarized original and positions only the matching recording using the supplied times', async () => {
    const data = timedPayload();
    API.recordingTranscript.mockResolvedValue({ data });
    const wrapper = create({ mediaHash: data.audio_sha256 });
    await flushPromises();
    expect(wrapper.find('[data-transcript-timing-limit]').exists()).toBe(false);
    expect(wrapper.get('[data-transcript-original]').text()).toBe(data.text);
    expect(wrapper.findAll('[data-transcript-segment]')).toHaveLength(2);
    await wrapper.findAll('[data-transcript-segment]')[1].trigger('click');
    expect(wrapper.emitted('seek')).toEqual([
      [
        {
          accountId: '1',
          recordingId: '15',
          callId: 'SYNTHETIC-call',
          audioHash: data.audio_sha256,
          seconds: 5.2,
        },
      ],
    ]);
    expect(API.recordingTranscript).toHaveBeenCalledTimes(1);
    expect(wrapper.find('audio').exists()).toBe(false);
  });

  it('requires the loaded audio digest and shows a mismatch without changing or fetching any audio', async () => {
    const data = timedPayload();
    API.recordingTranscript.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-transcript-audio-binding]').text()).toContain(
      'LOAD_AUDIO'
    );
    await wrapper.get('[data-transcript-segment]').trigger('click');
    expect(wrapper.emitted('seek')).toBeUndefined();
    await wrapper.setProps({ mediaHash: 'c'.repeat(64) });
    expect(wrapper.get('[data-transcript-audio-binding]').text()).toContain(
      'AUDIO_MISMATCH'
    );
    expect(
      wrapper.get('[data-transcript-segment]').attributes('disabled')
    ).toBeDefined();
    await wrapper.setProps({ mediaHash: data.audio_sha256 });
    expect(wrapper.find('[data-transcript-audio-binding]').exists()).toBe(
      false
    );
    expect(
      wrapper.get('[data-transcript-segment]').attributes('disabled')
    ).toBeUndefined();
    expect(wrapper.emitted('seek')).toBeUndefined();
  });

  it('follows actual playback position and does not highlight a gap or a different audio source', async () => {
    const data = timedPayload();
    API.recordingTranscript.mockResolvedValue({ data });
    const wrapper = create({ mediaHash: data.audio_sha256, currentTime: 1 });
    await flushPromises();
    expect(wrapper.get('[aria-current=true]').text()).toContain(
      'SYNTHETIC abertura'
    );
    await wrapper.setProps({ currentTime: 4 });
    expect(wrapper.find('[aria-current=true]').exists()).toBe(false);
    await wrapper.setProps({ currentTime: 10 });
    expect(wrapper.get('[aria-current=true]').text()).toContain(
      'Entrega pendente'
    );
    await wrapper.setProps({ mediaHash: '' });
    expect(wrapper.find('[aria-current=true]').exists()).toBe(false);
  });

  it('filters timed segments locally while retaining the untouched complete source text', async () => {
    const data = timedPayload();
    API.recordingTranscript.mockResolvedValue({ data });
    const wrapper = create({ mediaHash: data.audio_sha256 });
    await flushPromises();
    await wrapper.get('[data-transcript-search]').setValue('ENTREGA');
    expect(wrapper.findAll('[data-transcript-segment]')).toHaveLength(1);
    expect(wrapper.get('[data-transcript-segment]').text()).toContain('00:05');
    expect(wrapper.get('[data-transcript-original]').text()).toBe(data.text);
    await wrapper.get('[data-transcript-search]').setValue('inexistente');
    expect(wrapper.find('[data-transcript-no-matches]').exists()).toBe(true);
    expect(API.recordingTranscript).toHaveBeenCalledTimes(1);
  });

  it('explains a timing size limit without discarding the readable original', async () => {
    API.recordingTranscript.mockResolvedValue({
      data: payload({
        temporal_alignment: 'not_available_within_source_limit',
      }),
    });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-transcript-timing-limit]').text()).toContain(
      'SIZE_LIMIT'
    );
    expect(wrapper.get('[data-transcript-text]').text()).toContain(
      'SYNTHETIC original'
    );
    expect(wrapper.find('[data-transcript-segment]').exists()).toBe(false);
  });

  it.each([
    data => {
      data.segments[0].start = -1;
    },
    data => {
      data.segments[0].start = '0';
    },
    data => {
      data.segments[1].end = 17;
    },
    data => {
      data.segments[1].id = data.segments[0].id;
    },
    data => {
      data.segments.reverse();
    },
    data => {
      data.segments[0].text = '';
    },
    data => {
      data.audio_sha256 = '';
    },
    data => {
      data.timing_schema_version = 2;
    },
    data => {
      data.segments[0].speaker = { secret: 'invalid' };
    },
  ])(
    'rejects malformed timing without exposing a partial transcript (%#)',
    async damage => {
      const data = timedPayload();
      damage(data);
      API.recordingTranscript.mockResolvedValue({ data });
      const wrapper = create({ mediaHash: 'b'.repeat(64) });
      await flushPromises();
      expect(wrapper.get('[role=alert]').text()).toContain('ERROR');
      expect(wrapper.find('[data-transcript-text]').exists()).toBe(false);
      expect(wrapper.text()).not.toContain('Entrega pendente');
      expect(wrapper.emitted('seek')).toBeUndefined();
    }
  );

  it('removes timed controls immediately when selection changes and the new scope is denied', async () => {
    const data = timedPayload();
    API.recordingTranscript.mockResolvedValueOnce({ data });
    const wrapper = create({ mediaHash: data.audio_sha256 });
    await flushPromises();
    API.recordingTranscript.mockRejectedValueOnce({
      response: { status: 403 },
    });
    await wrapper.setProps({ recordingId: '22', callId: 'SYNTHETIC-other' });
    await flushPromises();
    expect(wrapper.find('[data-transcript-segment]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain('Entrega pendente');
    expect(wrapper.get('[role=alert]').text()).toContain('DENIED');
  });
});
