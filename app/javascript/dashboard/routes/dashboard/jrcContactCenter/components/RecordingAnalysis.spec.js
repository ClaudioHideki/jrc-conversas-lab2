import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import RecordingAnalysis from './RecordingAnalysis.vue';

const api = vi.hoisted(() => ({ qualityReview: vi.fn() }));
vi.mock('dashboard/api/jrcContactCenter', () => ({ default: api }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
enableAutoUnmount(afterEach);
const body = () => ({
  account_id: '1',
  recording_id: '15',
  source_sha256: 'a'.repeat(64),
  can_review: false,
  revision: 0,
  latest_review: null,
  original: {
    sentimento_cliente: 'positivo',
    nota_final: 0,
    sentiment_confidence: null,
    analysis_confidence: null,
    model: null,
    resumo_conversa: 'SYNTHETIC original <img src=x onerror=alert(1)>',
    themes: ['SYNTHETIC theme'],
    recommendations: [{ id: 'one', text: 'SYNTHETIC suggestion only' }],
  },
});
const create = () =>
  mount(RecordingAnalysis, { props: { accountId: '1', recordingId: '15' } });
beforeEach(() => {
  api.qualityReview.mockReset();
  api.qualityReview.mockResolvedValue({ data: body() });
});

describe('authorized original analysis in the existing recording popup', () => {
  it('shows the original analysis identity, exact reported state and source fingerprint independently of human revisions', async () => {
    const data = body();
    Object.assign(data.original, {
      id: 'SYNTHETIC-analysis-71',
      status: 'SYNTHETIC source state <script>never execute</script>',
    });
    data.revision = 7;
    api.qualityReview.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.find('[data-original-review-scope-note]').exists()).toBe(
      true
    );
    expect(wrapper.get('[data-analysis-source-id]').text()).toBe(
      data.original.id
    );
    expect(wrapper.get('[data-analysis-source-state]').text()).toBe(
      data.original.status
    );
    expect(wrapper.get('[data-analysis-source-version]').text()).toBe(
      data.source_sha256
    );
    expect(wrapper.find('script, button, input, form').exists()).toBe(false);
    expect(api.qualityReview).toHaveBeenCalledTimes(1);
  });

  it('does not invent source identity, completion or a valid version for missing or malformed metadata', async () => {
    const wrappers = [undefined, null, false, [], {}].map(status => {
      const data = body();
      data.original.status = status;
      data.source_sha256 = 'not-a-source-fingerprint';
      api.qualityReview.mockResolvedValueOnce({ data });
      return create();
    });
    await flushPromises();
    wrappers.forEach(wrapper => {
      ['id', 'state', 'version'].forEach(field => {
        expect(wrapper.get(`[data-analysis-source-${field}]`).text()).toContain(
          'UNKNOWN'
        );
      });
      wrapper.unmount();
    });
  });

  it('shows the native low analysis confidence as a caution without changing sentiment, score or enabling actions', async () => {
    const data = body();
    data.original.analysis_confidence = 'baixa';
    api.qualityReview.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-analysis-confidence]').text()).toContain(
      'CONFIDENCE_LOW'
    );
    expect(
      wrapper.get('[data-analysis-low-confidence]').attributes('role')
    ).toBe('status');
    expect(wrapper.get('[data-analysis-low-confidence]').text()).toContain(
      'LOW_CONFIDENCE_NOTE'
    );
    expect(wrapper.get('[data-analysis-original-sentiment]').text()).toBe(
      'positivo'
    );
    expect(wrapper.get('[data-analysis-original-score]').text()).toBe('0');
    expect(wrapper.find('button, form, input').exists()).toBe(false);
    expect(api.qualityReview).toHaveBeenCalledTimes(1);
  });

  it('uses only exact native confidence values and does not infer from score or transcription confidence', async () => {
    const cases = [
      [null, 'UNKNOWN'],
      [undefined, 'UNKNOWN'],
      [false, 'UNKNOWN'],
      [0.9, 'UNKNOWN'],
      ['BAIXA', 'UNKNOWN'],
      ['<script>confidence</script>', 'UNKNOWN'],
      ['alta', 'CONFIDENCE_HIGH'],
      ['media', 'CONFIDENCE_MEDIUM'],
    ];
    const wrappers = cases.map(([value]) => {
      const data = body();
      data.original.analysis_confidence = value;
      data.original.confianca_transcricao = 'alta';
      api.qualityReview.mockResolvedValueOnce({ data });
      return create();
    });
    await flushPromises();
    wrappers.forEach((wrapper, index) => {
      expect(wrapper.get('[data-analysis-confidence]').text()).toContain(
        cases[index][1]
      );
      expect(
        wrapper.find('[data-analysis-low-confidence], script').exists()
      ).toBe(false);
      wrapper.unmount();
    });
  });

  it('clears a low confidence source immediately after identity changes and does not retain it after denial', async () => {
    const data = body();
    data.original.analysis_confidence = 'baixa';
    api.qualityReview.mockResolvedValueOnce({ data });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.find('[data-analysis-low-confidence]').exists()).toBe(true);
    api.qualityReview.mockRejectedValueOnce({ response: { status: 403 } });
    await wrapper.setProps({ recordingId: '16' });
    expect(
      wrapper
        .find('[data-analysis-low-confidence], [data-analysis-confidence]')
        .exists()
    ).toBe(false);
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain('DENIED');
  });

  it('uses only the existing read endpoint and separates actual sentiment from quality zero and absent model/confidence', async () => {
    const wrapper = create();
    await flushPromises();
    expect(api.qualityReview).toHaveBeenCalledTimes(1);
    expect(api.qualityReview).toHaveBeenCalledWith('1', '15');
    expect(wrapper.get('[data-analysis-original-sentiment]').text()).toBe(
      'positivo'
    );
    expect(wrapper.get('[data-analysis-original-score]').text()).toBe('0');
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER.QUALITY_REVIEW.UNKNOWN'
    );
    expect(wrapper.find('input, textarea, form').exists()).toBe(false);
  });

  it('renders source text, themes and recommendations safely as read-only suggestions', async () => {
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-analysis-original-summary]').text()).toContain(
      '<img src=x onerror=alert(1)>'
    );
    expect(wrapper.find('img').exists()).toBe(false);
    expect(wrapper.text()).toContain('SYNTHETIC theme');
    expect(wrapper.text()).toContain('SYNTHETIC suggestion only');
    expect(wrapper.find('button').exists()).toBe(false);
  });

  it('keeps the persisted human summary distinct from the immutable original', async () => {
    const data = body();
    data.latest_review = {
      revision: 3,
      source_sha256: data.source_sha256,
      values: { adjusted_summary: 'SYNTHETIC human summary' },
    };
    api.qualityReview.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-analysis-latest-human]').text()).toContain(
      'SYNTHETIC human summary'
    );
    expect(wrapper.get('[data-analysis-original-summary]').text()).toContain(
      'SYNTHETIC original'
    );
    expect(wrapper.find('[data-analysis-older-human-source]').exists()).toBe(
      false
    );
  });

  it('identifies a human correction of an older original source without presenting it as the current inference', async () => {
    const data = body();
    data.latest_review = {
      revision: 2,
      source_sha256: 'b'.repeat(64),
      values: { adjusted_summary: 'SYNTHETIC historical human summary' },
    };
    api.qualityReview.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-analysis-older-human-source]').text()).toContain(
      'OLDER_SOURCE_REVIEW'
    );
    expect(wrapper.get('[data-analysis-original-summary]').text()).toContain(
      'SYNTHETIC original'
    );
  });

  it('does not turn an unavailable source into zero, empty sentiment or editable content and supports an explicit read retry', async () => {
    api.qualityReview.mockRejectedValueOnce({ response: { status: 503 } });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain(
      'SOURCE_UNAVAILABLE'
    );
    expect(wrapper.find('[data-analysis-original-score]').exists()).toBe(false);
    api.qualityReview.mockRejectedValueOnce({
      response: {
        status: 422,
        data: { error: 'quality_analysis_not_available' },
      },
    });
    await wrapper.get('[data-recording-analysis-retry]').trigger('click');
    await flushPromises();
    expect(api.qualityReview).toHaveBeenCalledTimes(2);
    expect(
      wrapper.get('[data-analysis-state="NO_ANALYSIS"]').attributes('role')
    ).toBe('status');
    expect(wrapper.find('[data-analysis-original-score]').exists()).toBe(false);
    await wrapper.get('[data-recording-analysis-retry]').trigger('click');
    await flushPromises();
    expect(api.qualityReview).toHaveBeenCalledTimes(3);
    expect(wrapper.get('[data-analysis-original-score]').text()).toBe('0');
  });

  it('rejects a response with a different account or recording before showing any original text', async () => {
    api.qualityReview.mockResolvedValue({
      data: { ...body(), account_id: '2' },
    });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain('ERROR');
    expect(wrapper.text()).not.toContain('SYNTHETIC original');
  });

  it('clears the previous source immediately when the selected identity changes and respects the actual native denial', async () => {
    const wrapper = create();
    await flushPromises();
    api.qualityReview.mockRejectedValueOnce({ response: { status: 403 } });
    await wrapper.setProps({ recordingId: '16' });
    expect(wrapper.find('[data-analysis-original-summary]').exists()).toBe(
      false
    );
    expect(
      wrapper
        .find(
          '[data-analysis-source-id], [data-analysis-source-state], [data-analysis-source-version]'
        )
        .exists()
    ).toBe(false);
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain('DENIED');
    expect(api.qualityReview).toHaveBeenLastCalledWith('1', '16');
  });

  it('ignores a late previous-account response after the new account read is denied', async () => {
    let finish;
    api.qualityReview.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = create();
    api.qualityReview.mockRejectedValueOnce({ response: { status: 401 } });
    await wrapper.setProps({ accountId: '2' });
    await flushPromises();
    finish({ data: body() });
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain('DENIED');
    expect(wrapper.text()).not.toContain('SYNTHETIC original');
  });

  it('presents the explicit native alert independently of positive sentiment and escapes its source reason', async () => {
    const data = body();
    data.original.alerta_supervisao = true;
    data.original.motivo_alerta = 'SYNTHETIC <script>source reason</script>';
    api.qualityReview.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-analysis-supervision-state]').text()).toContain(
      'SUPERVISION_PRESENT'
    );
    expect(wrapper.get('[data-analysis-supervision-reason]').text()).toContain(
      data.original.motivo_alerta
    );
    expect(wrapper.get('[data-analysis-original-sentiment]').text()).toBe(
      'positivo'
    );
    expect(wrapper.find('script, form, input').exists()).toBe(false);
    expect(wrapper.get('[data-analysis-original-score]').text()).toBe('0');
  });

  it('preserves an actual false flag when the original sentiment is negative without inferring criticality', async () => {
    const data = body();
    Object.assign(data.original, {
      sentimento_cliente: 'negativo',
      alerta_supervisao: false,
    });
    api.qualityReview.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-analysis-supervision-state]').text()).toContain(
      'SUPERVISION_ABSENT'
    );
    expect(wrapper.get('[data-analysis-original-sentiment]').text()).toBe(
      'negativo'
    );
    expect(wrapper.find('[data-analysis-supervision-reason]').exists()).toBe(
      false
    );
  });

  it('does not treat an absent or malformed flag as false or use JavaScript truthiness', async () => {
    const wrappers = [undefined, null, 'false', 0].map(value => {
      const data = body();
      data.original.alerta_supervisao = value;
      api.qualityReview.mockResolvedValueOnce({ data });
      return create();
    });
    await flushPromises();
    wrappers.forEach(wrapper => {
      expect(wrapper.get('[data-analysis-supervision-state]').text()).toContain(
        'UNKNOWN'
      );
      expect(wrapper.find('button').exists()).toBe(false);
      wrapper.unmount();
    });
  });

  it('does not replace the source alert with a human sentiment revision', async () => {
    const data = body();
    data.original.alerta_supervisao = false;
    data.latest_review = {
      revision: 1,
      source_sha256: data.source_sha256,
      values: {
        classification: 'negative',
        adjusted_summary: 'SYNTHETIC revised summary',
      },
    };
    api.qualityReview.mockResolvedValue({ data });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-analysis-latest-human]').text()).toContain(
      'SYNTHETIC revised summary'
    );
    expect(wrapper.get('[data-analysis-supervision-state]').text()).toContain(
      'SUPERVISION_ABSENT'
    );
    expect(wrapper.get('[data-analysis-original-sentiment]').text()).toBe(
      'positivo'
    );
  });

  it('distinguishes explicit native processing, failure, completion and unreported states without inventing analysis or actions', async () => {
    const cases = [
      ['processando', 'PROCESSING', 'status'],
      ['erro', 'PROCESSING_FAILED', 'alert'],
      ['concluido', 'COMPLETED_WITHOUT_RESULT', 'status'],
      ['not_reported', 'PROCESSING_NOT_REPORTED', 'status'],
    ];
    const wrappers = cases.map(([state]) => {
      api.qualityReview.mockRejectedValueOnce({
        response: {
          status: 422,
          data: {
            account_id: '1',
            recording_id: '15',
            error: 'quality_analysis_not_available',
            processing_state: state,
          },
        },
      });
      return create();
    });
    await flushPromises();
    wrappers.forEach((wrapper, index) => {
      const state = wrapper.get('[data-analysis-processing-state]');
      expect(state.attributes('data-analysis-processing-state')).toBe(
        cases[index][0]
      );
      expect(state.text()).toContain(cases[index][1]);
      expect(state.attributes('role')).toBe(cases[index][2]);
      expect(
        wrapper.find('[data-analysis-original-score], form, input').exists()
      ).toBe(false);
      expect(wrapper.findAll('button')).toHaveLength(1);
      wrapper.unmount();
    });
  });

  it('does not use malformed or other-account processing metadata in an absent-analysis response', async () => {
    const data = {
      account_id: '1',
      recording_id: '15',
      error: 'quality_analysis_not_available',
      processing_state: 'processando',
    };
    const wrappers = [
      { ...data, account_id: '2' },
      { ...data, recording_id: '16' },
      { ...data, processing_state: ['processando'] },
      { ...data, processing_state: '<script>SYNTHETIC-private-state</script>' },
    ].map(value => {
      api.qualityReview.mockRejectedValueOnce({
        response: { status: 422, data: value },
      });
      return create();
    });
    await flushPromises();
    wrappers.forEach(wrapper => {
      expect(wrapper.find('[data-analysis-processing-state]').exists()).toBe(
        false
      );
      expect(wrapper.get('[data-analysis-state]').text()).toContain(
        'NO_ANALYSIS'
      );
      expect(wrapper.text()).not.toContain('SYNTHETIC-private-state');
      wrapper.unmount();
    });
  });

  it('clears the previous processing state and ignores a late old-account failure after current access is denied', async () => {
    const data = {
      account_id: '1',
      recording_id: '15',
      error: 'quality_analysis_not_available',
      processing_state: 'processando',
    };
    api.qualityReview.mockRejectedValueOnce({
      response: { status: 422, data },
    });
    const wrapper = create();
    await flushPromises();
    expect(wrapper.get('[data-analysis-processing-state]').text()).toContain(
      'PROCESSING'
    );
    let rejectPrevious;
    api.qualityReview.mockReturnValueOnce(
      new Promise((resolve, reject) => {
        rejectPrevious = reject;
      })
    );
    await wrapper.get('[data-recording-analysis-retry]').trigger('click');
    expect(wrapper.find('[data-analysis-processing-state]').exists()).toBe(
      false
    );
    api.qualityReview.mockRejectedValueOnce({ response: { status: 401 } });
    await wrapper.setProps({ accountId: '2' });
    await flushPromises();
    rejectPrevious({ response: { status: 422, data } });
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain('DENIED');
    expect(wrapper.find('[data-analysis-processing-state]').exists()).toBe(
      false
    );
  });
});

describe('compact original Nico analysis in the existing context tab', () => {
  const context = () =>
    mount(RecordingAnalysis, {
      props: { accountId: '1', recordingId: '15', contextOnly: true },
    });
  it('reuses the exact authorized original summary and themes without rendering a second full analysis or a new action', async () => {
    const wrapper = context();
    await flushPromises();
    expect(wrapper.find('[data-original-review-scope-note]').exists()).toBe(
      false
    );
    expect(wrapper.text()).not.toContain(
      'JRC_CONTACT_CENTER.QUALITY_REVIEW.IMMUTABLE_ORIGINAL'
    );
    expect(wrapper.get('[data-context-native-analysis-summary]').text()).toBe(
      body().original.resumo_conversa
    );
    expect(
      wrapper.get('[data-context-native-analysis-themes]').text()
    ).toContain('SYNTHETIC theme');
    expect(wrapper.find('img, button, input, form').exists()).toBe(false);
    expect(wrapper.find('[data-analysis-original-score]').exists()).toBe(false);
    expect(wrapper.find('[data-analysis-source-version]').exists()).toBe(false);
    expect(api.qualityReview).toHaveBeenCalledTimes(1);
    expect(api.qualityReview).toHaveBeenCalledWith('1', '15');
  });
  it('keeps causal factors unreported rather than inferring them from sentiment themes suggestions or a human correction', async () => {
    const data = body();
    data.original.sentimento_cliente = 'negativo';
    data.original.themes = ['SYNTHETIC topic, not a causal factor'];
    data.original.context_factors = [
      'SYNTHETIC uncontracted data which must not be displayed',
    ];
    data.latest_review = {
      values: {
        adjusted_summary: 'SYNTHETIC human correction, not the original',
      },
    };
    api.qualityReview.mockResolvedValueOnce({ data });
    const wrapper = context();
    await flushPromises();
    expect(wrapper.get('[data-context-factors-not-reported]').text()).toContain(
      'NICO_FACTORS_NOT_REPORTED'
    );
    expect(wrapper.text()).not.toContain('SYNTHETIC uncontracted');
    expect(wrapper.text()).not.toContain('SYNTHETIC human correction');
    expect(wrapper.get('[data-context-native-analysis-summary]').text()).toBe(
      body().original.resumo_conversa
    );
  });
  it('shows unknown for a missing summary and filters invalid themes without manufacturing a contextual explanation', async () => {
    const data = body();
    data.original.resumo_conversa = null;
    data.original.themes = [false, {}, ' ', null];
    api.qualityReview.mockResolvedValueOnce({ data });
    const wrapper = context();
    await flushPromises();
    expect(
      wrapper.get('[data-context-native-analysis-summary]').text()
    ).toContain('UNKNOWN');
    expect(wrapper.find('[data-context-native-analysis-themes]').exists()).toBe(
      false
    );
    expect(wrapper.find('[data-analysis-latest-human]').exists()).toBe(false);
  });
  it.each([
    [503, 'SOURCE_UNAVAILABLE'],
    [403, 'DENIED'],
  ])(
    'preserves the existing explicit %s failure without displaying a source or fabricated summary',
    async (status, state) => {
      api.qualityReview.mockRejectedValueOnce({ response: { status } });
      const wrapper = context();
      await flushPromises();
      expect(
        wrapper.get('[data-analysis-state]').attributes('data-analysis-state')
      ).toBe(state);
      expect(
        wrapper.find('[data-context-native-analysis-summary]').exists()
      ).toBe(false);
      expect(
        wrapper.find('[data-context-native-analysis-themes]').exists()
      ).toBe(false);
      expect(wrapper.get('[data-recording-analysis-retry]').exists()).toBe(
        true
      );
    }
  );
  it('withdraws the former summary as soon as the account changes and rejects the new denied read', async () => {
    const wrapper = context();
    await flushPromises();
    expect(
      wrapper.find('[data-context-native-analysis-summary]').exists()
    ).toBe(true);
    api.qualityReview.mockRejectedValueOnce({ response: { status: 403 } });
    await wrapper.setProps({ accountId: '2' });
    await flushPromises();
    expect(
      wrapper.find('[data-context-native-analysis-summary]').exists()
    ).toBe(false);
    expect(wrapper.text()).not.toContain('SYNTHETIC original');
    expect(
      wrapper.get('[data-analysis-state]').attributes('data-analysis-state')
    ).toBe('DENIED');
  });
});

describe.each([false, true])(
  'same authorized original factors in compact context=%s',
  contextOnly => {
    it('renders transcript-supported estimates from the exact current source and never human-adjusted themes', async () => {
      const data = body();
      data.original.sentiment_factors = {
        schema_version: 1,
        state: 'reported',
        items: [
          {
            id: 'b'.repeat(64),
            text: 'SYNTHETIC explicit original factor',
            impact: 'negativo',
          },
        ],
      };
      data.latest_review = {
        source_sha256: data.source_sha256,
        revision: 1,
        values: {
          adjusted_summary: 'SYNTHETIC human summary',
          adjusted_themes: ['SYNTHETIC human theme'],
        },
      };
      api.qualityReview.mockResolvedValue({ data });
      const wrapper = mount(RecordingAnalysis, {
        props: { accountId: '1', recordingId: '15', contextOnly },
      });
      await flushPromises();
      expect(wrapper.get('[data-native-factor-text]').text()).toBe(
        'SYNTHETIC explicit original factor'
      );
      expect(wrapper.get('[data-native-factor-impact]').text()).toContain(
        'FACTOR_NEGATIVE'
      );
      expect(
        wrapper.find('[data-recording-sentiment-factors]').text()
      ).not.toContain('SYNTHETIC human theme');
      expect(api.qualityReview).toHaveBeenCalledTimes(1);
    });

    it('keeps the original summary available independently of invalid factor metadata', async () => {
      const data = body();
      data.original.sentiment_factors = {
        schema_version: 1,
        state: 'reported',
        items: [
          {
            id: 'foreign',
            text: 'SYNTHETIC unsupported factor',
            impact: 'positivo',
          },
        ],
      };
      api.qualityReview.mockResolvedValue({ data });
      const wrapper = mount(RecordingAnalysis, {
        props: { accountId: '1', recordingId: '15', contextOnly },
      });
      await flushPromises();
      const summary = contextOnly
        ? '[data-context-native-analysis-summary]'
        : '[data-analysis-original-summary]';
      expect(wrapper.get(summary).text()).toBe(data.original.resumo_conversa);
      expect(
        wrapper
          .get('[data-recording-sentiment-factors]')
          .attributes('data-factor-state')
      ).toBe('unavailable');
      expect(wrapper.find('[data-native-factor-text]').exists()).toBe(false);
    });
  }
);
