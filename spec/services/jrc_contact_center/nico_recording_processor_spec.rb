require 'rails_helper'

RSpec.describe JrcContactCenter::NicoRecordingProcessor, :pabx do
  self.use_transactional_tests = false
  include_context 'with owned native voice analysis IO'
  include_context 'with native authorized quality review source'

  let(:processor) { described_class.new(account: account, member: member, recording_id: record.id) }
  let(:supabase) do
    instance_double(JrcVoiceQuality::SupabaseClient, configured?: true, find_analysis: nil,
                                                    upsert_call!: { 'id' => 'synthetic-native-nico-registration' },
                                                    update_call_status!: nil, save_transcription!: nil, save_analysis!: nil)
  end
  let(:openai) do
    instance_double(JrcVoiceQuality::OpenaiClient, configured?: true, transcription_model: 'synthetic-transcription-model',
                                                  transcribe_with_timing!: { text: 'SYNTHETIC exact native transcript', timing: nil },
                                                  analyze!: { 'resumo_conversa' => 'SYNTHETIC native summary', 'nota_final' => 0 })
  end
  let(:audio) do
    pcm = "\0".b * 1_600
    'RIFF'.b + [36 + pcm.bytesize].pack('V') + 'WAVEfmt '.b +
      [16, 1, 1, 8_000, 16_000, 2, 16].pack('VvvVVvv') + 'data'.b + [pcm.bytesize].pack('V') + pcm
  end
  let(:pabx) { instance_double(Pabx::Provider, recording: { body: audio, content_type: 'audio/wav' }) }

  before do
    allow(JrcVoiceQuality::SupabaseClient).to receive(:new).and_return(supabase)
    allow(JrcVoiceQuality::OpenaiClient).to receive(:new).with(account: account).and_return(openai)
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(pabx)
    allow(SafeFetch).to receive(:fetch) { raise 'A native recording must not invent a source URL' }
  end

  it 'reuses the actual native bytes and existing account-scoped analysis engine without a fabricated recording URL' do
    result = processor.call
    expect(result).to include(status: 'analyzed', already_analyzed: false, mode: 'openai', call_id: record.external_unique_id)
    expect(supabase).to have_received(:upsert_call!).with(hash_including(account_id: account.id, call_id: record.external_unique_id))
    expect(supabase).to have_received(:save_transcription!).with(account_id: account.id, chamada_id: 'synthetic-native-nico-registration',
                                                               text: 'SYNTHETIC exact native transcript', model: 'synthetic-transcription-model')
    expect(supabase).to have_received(:save_analysis!).once
    expect(SafeFetch).not_to have_received(:fetch)
    expect(processor.provenance).to include('recording_id' => record.id.to_s, 'observed_audio_sha256' => Digest::SHA256.hexdigest(audio))
  end

  it 'refuses all provider I/O inside an enclosing transaction before reading or registering a remote analysis' do
    processor
    ApplicationRecord.transaction do
      expect { processor.call }.to raise_error(JrcContactCenter::OperationError, 'native_recording_requires_independent_transaction')
    end
    expect(supabase).not_to have_received(:find_analysis)
    expect(supabase).not_to have_received(:upsert_call!)
    expect(pabx).not_to have_received(:recording)
  end

  it 'preserves both processing and completion state transitions under the existing engine' do
    processor.call
    expect(supabase).to have_received(:update_call_status!).with(
      account_id: account.id, chamada_id: 'synthetic-native-nico-registration', status: 'processando'
    ).once
    expect(supabase).to have_received(:update_call_status!).with(
      account_id: account.id, chamada_id: 'synthetic-native-nico-registration', status: 'concluido'
    ).once
  end

  it 'returns an existing authorized analysis without downloading or inventing current audio evidence' do
    allow(supabase).to receive(:find_analysis).and_return(analysis)
    expect(processor.call).to eq(status: 'analyzed', already_analyzed: true, analysis: analysis)
    expect(pabx).not_to have_received(:recording)
    expect(openai).not_to have_received(:transcribe_with_timing!)
    expect(supabase).not_to have_received(:upsert_call!)
    expect(supabase).not_to have_received(:save_analysis!)
    expect(processor.provenance).to include('observed_audio_sha256' => nil, 'audio_read_for_execution' => false)
  end

  it 'rejects authority revoked during the initial analysis lookup before any new provider read' do
    allow(supabase).to receive(:find_analysis) do
      role.update!(permissions: ['jrc_contact_center_view', 'jrc_contact_center_recordings_view'])
      nil
    end
    expect { processor.call }.to raise_error(Pundit::NotAuthorizedError)
    expect(pabx).not_to have_received(:recording)
    expect(supabase).not_to have_received(:upsert_call!)
  end

  it 'rejects authority revoked during transcription before persisting its private result or requesting analysis' do
    allow(openai).to receive(:transcribe_with_timing!) do
      role.update!(permissions: ['jrc_contact_center_view', 'jrc_contact_center_recordings_view'])
      { text: 'SYNTHETIC withheld private transcript', timing: nil }
    end
    expect { processor.call }.to raise_error(Pundit::NotAuthorizedError)
    expect(supabase).not_to have_received(:save_transcription!)
    expect(openai).not_to have_received(:analyze!)
    expect(supabase).to have_received(:update_call_status!).with(
      account_id: account.id, chamada_id: 'synthetic-native-nico-registration', status: 'erro'
    ).once
  end

  it 'rejects authority revoked during analysis without persisting a result or completing the attempt' do
    allow(openai).to receive(:analyze!) do
      role.update!(permissions: ['jrc_contact_center_view', 'jrc_contact_center_recordings_view'])
      { 'resumo_conversa' => 'SYNTHETIC withheld private summary' }
    end
    expect { processor.call }.to raise_error(Pundit::NotAuthorizedError)
    expect(supabase).not_to have_received(:save_analysis!)
    expect(supabase).not_to have_received(:update_call_status!).with(hash_including(status: 'concluido'))
    expect(supabase).to have_received(:update_call_status!).with(
      account_id: account.id, chamada_id: 'synthetic-native-nico-registration', status: 'erro'
    ).once
  end

  it 'does not disclose a cached analysis after current authority is revoked by the remote lookup' do
    allow(supabase).to receive(:find_analysis) do
      role.update!(permissions: ['jrc_contact_center_view', 'jrc_contact_center_recordings_view'])
      analysis
    end
    expect { processor.call }.to raise_error(Pundit::NotAuthorizedError)
    expect(pabx).not_to have_received(:recording)
    expect(supabase).not_to have_received(:save_analysis!)
  end

  it 'preserves a native provider refusal and records one failure without attempting transcription' do
    allow(pabx).to receive(:recording).and_raise(Pabx::Error, 'TENANT_MISMATCH')
    expect { processor.call }.to raise_error(JrcVoiceQuality::RecordingError) do |error|
      expect(error.code).to eq(:native_recording_unavailable)
    end
    expect(openai).not_to have_received(:transcribe_with_timing!)
    expect(supabase).to have_received(:update_call_status!).with(
      account_id: account.id, chamada_id: 'synthetic-native-nico-registration', status: 'erro'
    ).once
  end
end
