require 'rails_helper'

RSpec.describe JrcVoiceQuality::OpenaiClient do
  let(:account) { create(:account) }
  let(:client) { described_class.new(account: account) }
  let!(:provider) do
    JrcAi::Provider.create!(account: account, name: 'Voice test', provider_type: 'openai',
                            default_model: 'account-voice-model', api_key: 'test-voice-account-key', active: true, default_provider: true)
  end

  it 'uses the account key, model and transcription model instead of a global credential' do
    provider.update!(settings: { transcription_model: 'account-transcription-model' })
    with_modified_env OPENAI_API_KEY: 'test-global-key' do
      expect(client.configured?).to be(true)
      expect(client.send(:api_key)).to eq('test-voice-account-key')
      expect(client.analysis_model).to eq('account-voice-model')
      expect(client.transcription_model).to eq('account-transcription-model')
    end
  end

  it 'does not use another account provider or the global key when this account has no active provider' do
    provider.update!(active: false)
    JrcAi::Provider.create!(account: create(:account), name: 'Other', provider_type: 'openai',
                            default_model: 'other-model', api_key: 'test-other-account-key', active: true)
    with_modified_env OPENAI_API_KEY: 'test-global-key' do
      expect(client.configured?).to be(false)
      expect { client.analyze!('Texto de teste') }.to raise_error(JrcVoiceQuality::AnalysisError, /Provedor de IA da conta/)
    end
  end

  it 'sends voice analysis through the account provider and preserves the report transcript' do
    transcript = 'Cliente: obrigado. Operador: estou à disposição.'
    analysis = JrcVoiceQuality::LocalAnalyzer.new(transcript).call
    stub_request(:post, 'https://api.openai.com/v1/chat/completions')
      .with(headers: { 'Authorization' => 'Bearer test-voice-account-key' }) do |request|
        body = JSON.parse(request.body)
        expect(body.fetch('model')).to eq('account-voice-model')
        expect(body.fetch('messages').last.fetch('content')).to include(transcript)
        true
      end.to_return(status: 200, body: { choices: [{ message: { content: analysis.to_json } }] }.to_json)
    result = client.analyze!(transcript)
    expect(result.fetch('texto_transcrito')).to eq(transcript)
    expect(result).to include('sentimento_cliente', 'sentimento_atendente', 'avaliacao_atendente')
  end

  it 'captures the response model instead of the configured model or generated content provenance' do
    transcript = 'SYNTHETIC source transcript'
    analysis = JrcVoiceQuality::LocalAnalyzer.new(transcript).call
    analysis[JrcVoiceQuality::AnalysisProvenance::KEY] = { 'model' => 'SYNTHETIC forged content' }
    stub_request(:post, 'https://api.openai.com/v1/chat/completions').to_return(status: 200, body: {
      model: 'synthetic-returned-model-1', choices: [{ message: { content: analysis.to_json } }]
    }.to_json)

    result = client.analyze!(transcript)

    expect(JrcVoiceQuality::AnalysisProvenance.from_analysis(result)).to eq('synthetic-returned-model-1')
    expect(result.fetch('texto_transcrito')).to eq(transcript)
    expect(provider.reload.default_model).to eq('account-voice-model')
    expect(result.to_json).not_to include('SYNTHETIC forged content')
  end

  it 'does not fall back to configuration or generated provenance when the response omits the model' do
    analysis = JrcVoiceQuality::LocalAnalyzer.new('SYNTHETIC transcript').call
    analysis[JrcVoiceQuality::AnalysisProvenance::KEY] = {
      'schema_version' => 1, 'origin' => 'provider_response', 'model' => 'synthetic-forged-model'
    }
    stub_request(:post, 'https://api.openai.com/v1/chat/completions').to_return(status: 200, body: {
      choices: [{ message: { content: analysis.to_json } }]
    }.to_json)

    result = client.analyze!('SYNTHETIC transcript')

    expect(result).not_to have_key(JrcVoiceQuality::AnalysisProvenance::KEY)
    expect(JrcVoiceQuality::AnalysisProvenance.from_analysis(result)).to be_nil
    expect(provider.reload.default_model).to eq('account-voice-model')
  end

  describe '#transcribe_with_timing!' do
    let(:call_id) { 'synthetic-call-1' }
    let(:text) { 'Bom dia. Como posso ajudar?' }
    let(:audio_bytes) { 'SYNTHETIC audio bytes for transcription provenance' }
    let(:audio) { Tempfile.new(['synthetic-transcription', '.wav']) }
    let(:transcription_url) { 'https://api.openai.com/v1/audio/transcriptions' }
    let(:arguments) { { tempfile: audio, filename: 'synthetic.wav', content_type: 'audio/wav', call_id: call_id } }

    before do
      audio.binmode
      audio.write(audio_bytes)
      audio.flush
    end

    after { audio.close! }

    it 'requests real segment timestamps only for a configured whisper model and binds them to the uploaded bytes' do
      provider.update!(settings: { transcription_model: 'whisper-1' })
      stub_request(:post, transcription_url).with(headers: { 'Authorization' => 'Bearer test-voice-account-key' }) do |request|
        expect(request.body).to include('name="model"', "\r\nwhisper-1\r\n", 'name="response_format"', "\r\nverbose_json\r\n")
        expect(request.body).to include('name="timestamp_granularities[]"', "\r\nsegment\r\n", audio_bytes)
        true
      end.to_return(status: 200, body: {
        text: text, duration: 4.0, segments: [{ id: 0, start: 0.25, end: 3.75, text: text }]
      }.to_json)

      result = client.transcribe_with_timing!(**arguments)

      expect(result.fetch(:text)).to eq(text)
      expect(result.fetch(:timing)).to include(
        'model' => 'whisper-1', 'call_id' => call_id, 'audio_sha256' => Digest::SHA256.hexdigest(audio_bytes),
        'text_sha256' => Digest::SHA256.hexdigest(text)
      )
      expect(result.fetch(:timing).fetch('segments')).to eq([{ 'id' => '0', 'start' => 0.25, 'end' => 3.75, 'text' => text }])
      expect(provider.reload.settings.fetch('transcription_model')).to eq('whisper-1')
    end

    it 'requests diarized output for the configured diarization model and preserves speaker-prefixed source text' do
      provider.update!(settings: { transcription_model: 'gpt-4o-transcribe-diarize' })
      original_text = "Agent: Bom dia.\n A: Preciso de ajuda."
      stub_request(:post, transcription_url).with do |request|
        expect(request.body).to include("\r\ngpt-4o-transcribe-diarize\r\n", 'name="response_format"', "\r\ndiarized_json\r\n")
        expect(request.body).to include('name="chunking_strategy"', "\r\nauto\r\n")
        expect(request.body).not_to include('timestamp_granularities')
        true
      end.to_return(status: 200, body: {
        text: original_text, duration: 5.0, segments: [
          { type: 'transcript.text.segment', id: 'seg_001', start: 0.0, end: 1.4, text: 'Bom dia.', speaker: 'agent' },
          { type: 'transcript.text.segment', id: 'seg_002', start: 1.4, end: 4.8, text: 'Preciso de ajuda.', speaker: 'A' }
        ]
      }.to_json)

      result = client.transcribe_with_timing!(**arguments)

      expect(result.fetch(:text)).to eq(original_text)
      expect(result.fetch(:timing).fetch('text_sha256')).to eq(Digest::SHA256.hexdigest(original_text))
      expect(result.fetch(:timing).fetch('segments').pluck('speaker')).to eq(%w[agent A])
      expect(provider.reload.settings.fetch('transcription_model')).to eq('gpt-4o-transcribe-diarize')
    end

    it 'keeps the existing default model and returns text without inferred timing' do
      original_settings = provider.settings.deep_dup
      stub_request(:post, transcription_url).with do |request|
        expect(request.body).to include('name="model"', "\r\ngpt-4o-mini-transcribe\r\n", 'name="language"', "\r\npt\r\n")
        expect(request.body).not_to include('response_format', 'timestamp_granularities', 'chunking_strategy')
        true
      end.to_return(status: 200, body: { text: text }.to_json)

      expect(client.transcribe_with_timing!(**arguments)).to eq(text: text, timing: nil)
      expect(provider.reload.settings).to eq(original_settings)
    end

    it 'preserves custom legacy model selection and the string-returning transcribe interface' do
      provider.update!(settings: { transcription_model: 'account-transcription-model' })
      stub_request(:post, transcription_url).with do |request|
        expect(request.body).to include('name="model"', "\r\naccount-transcription-model\r\n")
        expect(request.body).not_to include('response_format', 'timestamp_granularities', 'chunking_strategy')
        true
      end.to_return(status: 200, body: { text: text }.to_json)

      expect(client.transcribe!(**arguments.except(:call_id))).to eq(text)
      expect(provider.reload.settings.fetch('transcription_model')).to eq('account-transcription-model')
    end

    it 'uses the documented languages field only when the account explicitly selects gpt-transcribe' do
      provider.update!(settings: { transcription_model: 'gpt-transcribe' })
      stub_request(:post, transcription_url).with do |request|
        expect(request.body).to include('name="model"', "\r\ngpt-transcribe\r\n", 'name="languages[]"', "\r\npt\r\n")
        expect(request.body).not_to include('name="language"', 'response_format', 'timestamp_granularities')
        true
      end.to_return(status: 200, body: { text: text }.to_json)

      expect(client.transcribe_with_timing!(**arguments)).to eq(text: text, timing: nil)
      expect(provider.reload.settings.fetch('transcription_model')).to eq('gpt-transcribe')
    end

    it 'reports invalid source timestamps instead of fabricating or silently accepting them' do
      provider.update!(settings: { transcription_model: 'whisper-1' })
      stub_request(:post, transcription_url).to_return(status: 200, body: {
        text: text, duration: 4, segments: [{ id: 0, start: 0, end: 9, text: text }]
      }.to_json)

      expect { client.transcribe_with_timing!(**arguments) }
        .to raise_error(JrcVoiceQuality::TranscriptionError) { |error| expect(error.code).to eq(:transcription_timing_invalid) }
    end

    it 'reports a malformed transcription response without converting objects to transcript text' do
      stub_request(:post, transcription_url).to_return(status: 200, body: { text: { unexpected: 'object' } }.to_json)

      expect { client.transcribe_with_timing!(**arguments) }
        .to raise_error(JrcVoiceQuality::TranscriptionError) { |error| expect(error.code).to eq(:transcription_failed) }
    end

    it 'reports malformed JSON as a transcription error' do
      stub_request(:post, transcription_url).to_return(status: 200, body: '{invalid json')

      expect { client.transcribe_with_timing!(**arguments) }
        .to raise_error(JrcVoiceQuality::TranscriptionError) { |error| expect(error.code).to eq(:transcription_failed) }
    end
  end

  describe 'source-bound segment sentiment in the existing analysis request' do
    let(:text) { 'SYNTHETIC first. SYNTHETIC second.' }
    let(:call_id) { 'synthetic-segment-analysis-call' }
    let(:timing) do
      JrcVoiceQuality::TranscriptionTiming.capture(
        payload: { 'duration' => 5, 'segments' => [
          { 'id' => 0, 'start' => 0, 'end' => 2, 'text' => 'SYNTHETIC first.' },
          { 'id' => 1, 'start' => 2, 'end' => 5, 'text' => 'SYNTHETIC second.' }
        ] }, text: text, model: 'whisper-1', call_id: call_id, audio_sha256: Digest::SHA256.hexdigest('SYNTHETIC audio')
      )
    end
    let(:analysis) { JrcVoiceQuality::LocalAnalyzer.new(text).call }
    let(:url) { 'https://api.openai.com/v1/chat/completions' }

    it 'uses one existing request and account provider with a strict per-segment schema and preserves real source IDs' do
      analysis[JrcVoiceQuality::SegmentSentiment::PROVIDER_KEY] = [
        { 'segment_id' => '0', 'sentimento' => 'negativo', 'confianca' => 'media' },
        { 'segment_id' => '1', 'sentimento' => 'critico', 'confianca' => 'baixa' }
      ]
      analysis[JrcVoiceQuality::SegmentSentiment::KEY] = { 'model' => 'SYNTHETIC forged model', 'audio_sha256' => 'x' * 64 }
      stub_request(:post, url).with do |request|
        body = JSON.parse(request.body)
        schema = body.fetch('response_format').fetch('json_schema')
        observed = { model: body.fetch('model'), strict: schema.fetch('strict'),
                     required: schema.fetch('schema').fetch('required'),
                     items: schema.fetch('schema').fetch('properties').fetch('sentimento_por_trecho').fetch('items'),
                     prompt: body.fetch('messages').last.fetch('content') }
        expect(observed).to include(
          model: 'account-voice-model', strict: true, required: include('sentimento_por_trecho'),
          items: include('additionalProperties' => false, 'required' => %w[segment_id sentimento confianca]),
          prompt: include(text, 'SYNTHETIC first.', 'SYNTHETIC second.')
        )
        true
      end.to_return(status: 200, body: { model: 'synthetic-actual-segment-model', choices: [{ message: { content: analysis.to_json } }] }.to_json)

      result = client.analyze!(text, timing: timing, call_id: call_id)

      expect(result.fetch(JrcVoiceQuality::SegmentSentiment::KEY)).to include(
        'call_id' => call_id, 'model' => 'synthetic-actual-segment-model', 'audio_sha256' => timing.fetch('audio_sha256')
      )
      expect(result.fetch(JrcVoiceQuality::SegmentSentiment::KEY).fetch('estimates').pluck('segment_id')).to eq(%w[0 1])
      expect(result).not_to have_key(JrcVoiceQuality::SegmentSentiment::PROVIDER_KEY)
      expect(result.to_json).not_to include('SYNTHETIC forged model')
      expect(WebMock).to have_requested(:post, url).once
    end

    it 'keeps the legacy request and removes generated segment claims when no real timing source is available' do
      analysis[JrcVoiceQuality::SegmentSentiment::PROVIDER_KEY] = [{ 'segment_id' => 'invented' }]
      analysis[JrcVoiceQuality::SegmentSentiment::KEY] = { 'model' => 'SYNTHETIC forged model' }
      stub_request(:post, url).with do |request|
        body = JSON.parse(request.body)
        schema = body.fetch('response_format').fetch('json_schema').fetch('schema')
        expect(schema.fetch('properties')).not_to have_key('sentimento_por_trecho')
        expect(schema.fetch('required')).not_to include('sentimento_por_trecho')
        expected = "Analise a ligacao abaixo como monitoria de qualidade de call center.\n\nTranscricao:\n#{text}\n"
        expect(body.fetch('messages').last.fetch('content')).to eq(expected)
        true
      end.to_return(status: 200, body: { choices: [{ message: { content: analysis.to_json } }] }.to_json)

      result = client.analyze!(text)

      expect(result).not_to have_key(JrcVoiceQuality::SegmentSentiment::KEY)
      expect(result).not_to have_key(JrcVoiceQuality::SegmentSentiment::PROVIDER_KEY)
      expect(result).not_to have_key(JrcVoiceQuality::SegmentSentiment::OMISSION_KEY)
    end

    it 'preserves valid aggregate analysis while explicitly reporting an invalid segment response' do
      analysis[JrcVoiceQuality::SegmentSentiment::PROVIDER_KEY] = false
      stub_request(:post, url).to_return(status: 200, body: { choices: [{ message: { content: analysis.to_json } }] }.to_json)

      result = client.analyze!(text, timing: timing, call_id: call_id)

      expect(result.fetch('texto_transcrito')).to eq(text)
      expect(result).to have_key('avaliacao_atendente')
      expect(result).not_to have_key(JrcVoiceQuality::SegmentSentiment::KEY)
      expect(result.fetch(JrcVoiceQuality::SegmentSentiment::OMISSION_KEY)).to eq('invalid_provider_result')
    end

    it 'rejects a changed call or invalid timeline before sending the transcript to the provider' do
      expect { client.analyze!(text, timing: timing, call_id: 'synthetic-foreign-call') }
        .to raise_error(JrcVoiceQuality::AnalysisError) { |error| expect(error.code).to eq(:transcription_timing_invalid) }
      expect(WebMock).not_to have_requested(:post, url)
    end

    it 'reports a non-object analysis as a controlled error instead of a runtime failure' do
      stub_request(:post, url).to_return(status: 200, body: { choices: [{ message: { content: '[]' } }] }.to_json)

      expect { client.analyze!(text) }.to raise_error(JrcVoiceQuality::AnalysisError) { |error| expect(error.code).to eq(:analysis_failed) }
    end
  end

  describe 'optional original sentiment factors' do
    let(:transcript) { 'SYNTHETIC Cliente: o prazo preocupa. Agente: entrega confirmada para sexta.' }
    let(:factors) { [{ 'text' => 'SYNTHETIC prazo', 'evidence' => 'o prazo preocupa.', 'impact' => 'negativo' }] }

    it 'uses the current account provider and existing request to ask for transcript-supported factors without temporal requirements' do
      analysis = JrcVoiceQuality::LocalAnalyzer.new(transcript).call.merge('fatores_sentimento' => factors)
      stub_request(:post, 'https://api.openai.com/v1/chat/completions')
        .with(headers: { 'Authorization' => 'Bearer test-voice-account-key' }) do |request|
          body = JSON.parse(request.body)
          schema = body.fetch('response_format').fetch('json_schema').fetch('schema')
          expect(schema.fetch('required')).to include('fatores_sentimento')
          expect(schema.fetch('properties').fetch('fatores_sentimento').fetch('items').fetch('required'))
            .to contain_exactly('text', 'evidence', 'impact')
          expect(body.fetch('messages').first.fetch('content')).to include('citacao literal', 'nao causas comprovadas')
          expect(body.fetch('messages').last.fetch('content')).to include(transcript)
          true
        end.to_return(status: 200, body: { model: 'synthetic-source-model', choices: [{ message: { content: analysis.to_json } }] }.to_json)

      result = client.analyze!(transcript, call_id: 'synthetic-factor-call')
      expect(result).not_to have_key(JrcVoiceQuality::SentimentFactors::KEY)
      expect(result.fetch('texto_transcrito')).to eq(transcript)
      expect(result.fetch('fatores_sentimento')).to eq(factors)
    end

    it 'does not let an unsupported factor invent evidence or prevent the original summary and quality result' do
      analysis = JrcVoiceQuality::LocalAnalyzer.new(transcript).call
      analysis['fatores_sentimento'] = [factors.sole.merge('evidence' => 'SYNTHETIC quote from another call')]
      stub_request(:post, 'https://api.openai.com/v1/chat/completions')
        .to_return(status: 200, body: { choices: [{ message: { content: analysis.to_json } }] }.to_json)

      result = client.analyze!(transcript, call_id: 'synthetic-factor-call')
      expect(result.fetch('resumo_conversa')).to eq(analysis.fetch('resumo_conversa'))
      expect(result.fetch('texto_transcrito')).to eq(transcript)
      expect(result.fetch('fatores_sentimento').sole.fetch('evidence')).to eq('SYNTHETIC quote from another call')
      expect(result.fetch('nota_final')).to be_a(Integer)
    end

    it 'preserves provider compatibility when an old response omits factors without generating them from local quality points' do
      analysis = JrcVoiceQuality::LocalAnalyzer.new(transcript).call
      stub_request(:post, 'https://api.openai.com/v1/chat/completions')
        .to_return(status: 200, body: { choices: [{ message: { content: analysis.to_json } }] }.to_json)

      result = client.analyze!(transcript, call_id: 'synthetic-factor-call')
      expect(result).not_to have_key('fatores_sentimento')
      expect(result).not_to have_key(JrcVoiceQuality::SentimentFactors::KEY)
      expect(result.fetch('resumo_conversa')).to eq(analysis.fetch('resumo_conversa'))
    end
  end
end
