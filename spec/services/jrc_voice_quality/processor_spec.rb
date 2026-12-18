require 'rails_helper'

RSpec.describe JrcVoiceQuality::Processor do
  let(:account) { instance_double(Account, id: 42) }
  let(:user) { instance_double(User, id: 73, available_name: 'Operador sintético') }
  let(:credential) { instance_double(SipCredential, history_extension: '1001') }
  let(:supabase) { instance_double(JrcVoiceQuality::SupabaseClient, configured?: true) }
  let(:openai) { instance_double(JrcVoiceQuality::OpenaiClient, configured?: true, transcription_model: 'whisper-1') }
  let(:call) { { unique_id: 'synthetic-call-1', recording_url: 'https://recordings.example.test/synthetic.wav' } }
  let(:text) { 'Bom dia. Como posso ajudar?' }
  let(:audio) { Tempfile.new(['synthetic-processor', '.wav']) }
  let(:download) { SafeFetch::Result.new(tempfile: audio, filename: 'synthetic.wav', content_type: 'audio/wav') }
  let(:timing) do
    JrcVoiceQuality::TranscriptionTiming.capture(
      payload: { 'duration' => 4, 'segments' => [{ 'id' => 0, 'start' => 0.25, 'end' => 3.75, 'text' => text }] },
      text: text, model: 'whisper-1', call_id: call.fetch(:unique_id), audio_sha256: Digest::SHA256.file(audio.path).hexdigest
    )
  end
  let(:analysis) do
    {
      'status_monitoria' => 'concluido', 'resumo_conversa' => 'Conversa sintética.',
      'avaliacao_atendente' => { 'nota_final' => 85 }, 'texto_transcrito' => 'Texto modificado pela análise.',
      'transcription_timing' => { 'segments' => [{ 'start' => 123, 'end' => 456, 'text' => 'Inventado pela análise.' }] },
      'transcription_timing_unavailable' => 'Inventado pela análise.'
    }
  end
  let(:processor) { described_class.new(account: account, user: user, credential: credential, call: call) }

  # Shared by initial contention and reuse-after-success; all three conflict
  # assertions remain active in both contexts, in addition to provider effects.
  def expect_native_busy_request
    expect { processor.call }.to raise_error do |error|
      expect(error.class.name).to eq('JrcVoiceQuality::RecordingError')
      expect(error.code).to eq(:analysis_in_progress)
    end
  end

  before do
    audio.binmode
    audio.write('SYNTHETIC processor audio bytes')
    audio.flush
    allow(JrcVoiceQuality::SupabaseClient).to receive(:new).and_return(supabase)
    allow(JrcVoiceQuality::OpenaiClient).to receive(:new).with(account: account).and_return(openai)
    allow(supabase).to receive(:find_analysis).with(account_id: 42, call_id: 'synthetic-call-1').and_return(nil)
    allow(supabase).to receive(:upsert_call!).and_return('id' => 'synthetic-native-call-1')
    allow(supabase).to receive(:save_transcription!)
    allow(supabase).to receive(:save_analysis!)
    allow(supabase).to receive(:update_call_status!)
    allow(SafeFetch).to receive(:fetch).and_yield(download)
    allow(openai).to receive(:transcribe_with_timing!).and_return(text: text, timing: timing)
    allow(openai).to receive(:analyze!).with(text, timing: nil, call_id: call.fetch(:unique_id)).and_return(analysis)
    allow(openai).to receive(:analyze!).with(text, timing: timing, call_id: call.fetch(:unique_id)).and_return(analysis)
  end

  after { audio.close! }

  it 'refuses a contended request before provider lookup or writes without marking another in-progress analysis as failed' do
    guard = instance_double(JrcVoiceQuality::CallProcessingLock)
    failure = JrcVoiceQuality::RecordingError.new('SYNTHETIC analysis in progress', code: :analysis_in_progress)
    allow(JrcVoiceQuality::CallProcessingLock).to receive(:new).with(account_id: 42, call_id: call.fetch(:unique_id)).and_return(guard)
    allow(guard).to receive(:call).and_raise(failure)

    expect_native_busy_request
    expect(supabase).not_to have_received(:find_analysis)
    expect(supabase).not_to have_received(:upsert_call!)
    expect(supabase).not_to have_received(:update_call_status!)
    expect(supabase).not_to have_received(:save_analysis!)
    expect(openai).not_to have_received(:transcribe_with_timing!)
    expect(openai).not_to have_received(:analyze!)
  end

  it 'records a provider failure before releasing its own per-call coordination lock' do
    guard = instance_double(JrcVoiceQuality::CallProcessingLock)
    owned = false
    allow(JrcVoiceQuality::CallProcessingLock).to receive(:new).and_return(guard)
    allow(guard).to receive(:call) do |&work|
      owned = true
      begin
        work.call
      ensure
        owned = false
      end
    end
    failure = JrcVoiceQuality::TranscriptionError.new('SYNTHETIC provider failure', code: :transcription_failed)
    allow(openai).to receive(:transcribe_with_timing!).and_raise(failure)
    allow(supabase).to receive(:update_call_status!) do |**values|
      expect(owned).to be(true) if values[:status] == 'erro'
    end

    expect { processor.call }.to raise_error(JrcVoiceQuality::TranscriptionError)
    expect(owned).to be(false)
    expect(supabase).to have_received(:update_call_status!).with(account_id: 42, chamada_id: 'synthetic-native-call-1', status: 'erro').once
  end

  it 'never marks a previous successful request as failed if a reused processor meets contention' do
    processor.call
    guard = instance_double(JrcVoiceQuality::CallProcessingLock)
    failure = JrcVoiceQuality::RecordingError.new('SYNTHETIC busy', code: :analysis_in_progress)
    allow(JrcVoiceQuality::CallProcessingLock).to receive(:new).and_return(guard)
    allow(guard).to receive(:call).and_raise(failure)

    expect_native_busy_request
    expect(supabase).to have_received(:update_call_status!).with(account_id: 42, chamada_id: 'synthetic-native-call-1', status: 'concluido').once
    expect(supabase).not_to have_received(:update_call_status!).with(hash_including(status: 'erro'))
    expect(supabase).to have_received(:upsert_call!).once
    expect(openai).to have_received(:transcribe_with_timing!).once
  end

  it 'does not reuse a previous registration when a later analysis lookup fails before registering its own call' do
    processor.call
    failure = JrcVoiceQuality::ConfigurationError.new('SYNTHETIC lookup failure', code: :supabase_error)
    allow(supabase).to receive(:find_analysis).and_raise(failure)

    expect { processor.call }.to raise_error(JrcVoiceQuality::ConfigurationError)
    expect(supabase).to have_received(:upsert_call!).once
    expect(supabase).not_to have_received(:update_call_status!).with(hash_including(status: 'erro'))
  end

  describe 'failed recording downloads' do
    let(:guard) { instance_double(JrcVoiceQuality::CallProcessingLock) }
    let(:owned) { { lock: false, failure_states: [] } }

    def expect_no_failed_download_effects
      expect(supabase).not_to have_received(:update_call_status!).with(hash_including(status: 'concluido'))
      expect(supabase).not_to have_received(:save_transcription!)
      expect(supabase).not_to have_received(:save_analysis!)
      expect(openai).not_to have_received(:transcribe_with_timing!)
      expect(openai).not_to have_received(:analyze!)
    end

    before do
      allow(JrcVoiceQuality::CallProcessingLock).to receive(:new).and_return(guard)
      allow(guard).to receive(:call) do |&work|
        owned[:lock] = true
        begin
          work.call
        ensure
          owned[:lock] = false
        end
      end
      allow(supabase).to receive(:update_call_status!) do |**values|
        owned[:failure_states] << owned[:lock] if values[:status] == 'erro'
      end
    end

    {
      SafeFetch::InvalidUrlError => :invalid_recording_url,
      SafeFetch::UnsafeUrlError => :unsafe_recording_url,
      SafeFetch::HttpError => :recording_unavailable,
      SafeFetch::FileTooLargeError => :recording_too_large,
      SafeFetch::UnsupportedContentTypeError => :unsupported_audio,
      SafeFetch::FetchError => :recording_timeout
    }.each do |failure_class, expected_code|
      it "records its own failure under the lock and preserves the public code for #{failure_class.name}" do
        allow(SafeFetch).to receive(:fetch).and_raise(failure_class.new('SYNTHETIC download failure'))

        expect { processor.call }.to raise_error do |error|
          expect(error.class.name).to eq('JrcVoiceQuality::RecordingError')
          expect(error.code).to eq(expected_code)
        end
        expect(owned).to eq(lock: false, failure_states: [true])
        expect(supabase).to have_received(:update_call_status!).with(account_id: 42, chamada_id: 'synthetic-native-call-1', status: 'erro').once
        expect_no_failed_download_effects
      end
    end
  end

  it 'marks an existing failed registration as processing before retrying its recording without rewriting a successful analysis' do
    allow(supabase).to receive(:upsert_call!).and_return('id' => 'synthetic-native-call-1', 'status' => 'erro')
    expect(supabase).to receive(:update_call_status!).with(
      account_id: 42, chamada_id: 'synthetic-native-call-1', status: 'processando'
    ).ordered
    expect(SafeFetch).to receive(:fetch).ordered.and_yield(download)
    expect(supabase).to receive(:update_call_status!).with(
      account_id: 42, chamada_id: 'synthetic-native-call-1', status: 'concluido'
    ).once.ordered

    expect(processor.call).to include(status: 'analyzed', already_analyzed: false)
  end

  it 'persists the original transcript and only timing validated from the same recording and call' do
    result = processor.call

    expect(openai).to have_received(:transcribe_with_timing!).with(
      tempfile: audio, filename: 'synthetic.wav', content_type: 'audio/wav', call_id: 'synthetic-call-1'
    )
    expect(supabase).to have_received(:save_transcription!).with(
      account_id: 42, chamada_id: 'synthetic-native-call-1', text: text, model: 'whisper-1'
    )
    expect(supabase).to have_received(:save_analysis!).with(
      account_id: 42, chamada_id: 'synthetic-native-call-1', analysis: hash_including('texto_transcrito' => text, 'transcription_timing' => timing)
    )
    expect(result).to include(status: 'analyzed', already_analyzed: false, mode: 'openai', call_id: 'synthetic-call-1')
    expect(result.fetch(:analysis).fetch(:payload_completo)).not_to have_key('transcription_timing_unavailable')
    expect(result.fetch(:analysis).fetch(:texto_transcrito)).to eq(text)
    expect(supabase).to have_received(:update_call_status!).with(account_id: 42, chamada_id: 'synthetic-native-call-1', status: 'concluido')
  end

  it 'sends only the validated transcription timing and exact native call to the existing analysis client' do
    processor.call

    expect(openai).to have_received(:analyze!).with(text, timing: timing, call_id: 'synthetic-call-1').once
  end

  it 'removes invented timing and omission claims when the configured transcriber returns only text' do
    allow(openai).to receive(:transcribe_with_timing!).and_return(text: text, timing: nil)

    result = processor.call
    persisted = result.fetch(:analysis).fetch(:payload_completo)

    expect(persisted.fetch('texto_transcrito')).to eq(text)
    expect(persisted).not_to have_key('transcription_timing')
    expect(persisted).not_to have_key('transcription_timing_unavailable')
    expect(openai).to have_received(:analyze!).with(text, timing: nil, call_id: call.fetch(:unique_id)).once
    expect(supabase).to have_received(:save_analysis!).with(account_id: 42, chamada_id: 'synthetic-native-call-1', analysis: persisted)
  end

  it 'preserves the real transcription timing when analysis uses the existing local fallback' do
    allow(openai).to receive(:analyze!).with(text, timing: timing, call_id: call.fetch(:unique_id))
                                       .and_raise(JrcVoiceQuality::AnalysisError.new('Falha sintética de análise.', code: :analysis_failed))

    result = processor.call

    expect(result.fetch(:mode)).to eq('open_source_local_fallback')
    expect(result.fetch(:analysis).fetch(:payload_completo)).to include('texto_transcrito' => text, 'transcription_timing' => timing)
    expect(supabase).to have_received(:save_analysis!).with(
      account_id: 42, chamada_id: 'synthetic-native-call-1', analysis: hash_including('texto_transcrito' => text, 'transcription_timing' => timing)
    )
  end

  it 'returns an existing historical analysis without regenerating, backfilling or rewriting its source' do
    existing = { 'id' => 'synthetic-existing-analysis', 'texto_transcrito' => 'Texto histórico.', 'payload_completo' => {}.freeze }.freeze
    allow(supabase).to receive(:find_analysis).with(account_id: 42, call_id: 'synthetic-call-1').and_return(existing)

    expect(processor.call).to eq(status: 'analyzed', already_analyzed: true, analysis: existing)
    expect(SafeFetch).not_to have_received(:fetch)
    expect(openai).not_to have_received(:transcribe_with_timing!)
    expect(supabase).not_to have_received(:upsert_call!)
    expect(supabase).not_to have_received(:save_transcription!)
    expect(supabase).not_to have_received(:save_analysis!)
    expect(supabase).not_to have_received(:update_call_status!)
  end

  it 'does not persist an analysis or transcript after invalid timing is rejected by the transcription client' do
    allow(openai).to receive(:transcribe_with_timing!)
      .and_raise(JrcVoiceQuality::TranscriptionError.new('Tempo inválido.', code: :transcription_timing_invalid))

    expect { processor.call }
      .to raise_error(JrcVoiceQuality::TranscriptionError) { |error| expect(error.code).to eq(:transcription_timing_invalid) }
    expect(supabase).not_to have_received(:save_transcription!)
    expect(supabase).not_to have_received(:save_analysis!)
    expect(openai).not_to have_received(:analyze!)
    expect(supabase).to have_received(:update_call_status!).with(account_id: 42, chamada_id: 'synthetic-native-call-1', status: 'erro')
  end

  it 'does not persist an unreadable analysis or hide snapshot overflow behind a second analysis fallback' do
    analysis['resumo_conversa'] = 'a' * JrcContactCenter::QualityAnalysisSnapshot::MAX_BYTES
    allow(JrcVoiceQuality::LocalAnalyzer).to receive(:new).and_call_original

    expect { processor.call }
      .to raise_error(JrcVoiceQuality::AnalysisError) { |error| expect(error.code).to eq(:analysis_source_too_large) }
    expect(supabase).not_to have_received(:save_analysis!)
    expect(JrcVoiceQuality::LocalAnalyzer).not_to have_received(:new)
    expect(supabase).to have_received(:update_call_status!).with(account_id: 42, chamada_id: 'synthetic-native-call-1', status: 'erro')
  end

  it 'binds supported factor estimates to the native account, exact call and original transcript before persistence' do
    analysis['fatores_sentimento'] = [{ 'text' => 'SYNTHETIC greeting', 'evidence' => 'Bom dia.', 'impact' => 'positivo' }]
    result = processor.call
    payload = result.fetch(:analysis).fetch(:payload_completo)
    factors = JrcVoiceQuality::SentimentFactors.from_analysis(
      analysis: payload, account_id: account.id, call_id: call.fetch(:unique_id), text: text
    )
    expect(factors.fetch('items').sole).to include('text' => 'SYNTHETIC greeting', 'impact' => 'positivo')
    expect(supabase).to have_received(:save_analysis!).with(account_id: 42, chamada_id: 'synthetic-native-call-1', analysis: payload)
    expect(payload.fetch(JrcVoiceQuality::SentimentFactors::KEY)).to include('account_id' => '42', 'call_id' => 'synthetic-call-1')
    expect(payload.fetch('texto_transcrito')).to eq(text)
  end

  it 'keeps valid summary and timing when unsupported oversized factor content is rejected' do
    analysis['fatores_sentimento'] = [{ 'text' => 'x' * JrcContactCenter::QualityAnalysisSnapshot::MAX_BYTES,
                                        'evidence' => 'SYNTHETIC foreign quote', 'impact' => 'positivo' }]
    result = processor.call
    payload = result.fetch(:analysis).fetch(:payload_completo)
    expect(payload.fetch(JrcVoiceQuality::SentimentFactors::KEY).fetch('state')).to eq('invalid')
    expect(payload).not_to have_key('fatores_sentimento')
    expect(payload).to include('texto_transcrito' => text, 'transcription_timing' => timing, 'resumo_conversa' => 'Conversa sintética.')
    expect(result.fetch(:mode)).to eq('openai')
  end
end
