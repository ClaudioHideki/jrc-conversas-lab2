require 'rails_helper'

# Real native account/unit/extension scopes; only binary provider I/O is replaced.
RSpec.describe JrcContactCenter::NicoRecordingSource, :pabx do
  self.use_transactional_tests = false
  include_context 'with owned native voice analysis IO'
  include_context 'with native authorized quality review source'

  let(:source) { described_class.new(account: account, member: member, recording_id: record.id) }
  let(:audio) do
    pcm = "\0".b * 1_600
    'RIFF'.b + [36 + pcm.bytesize].pack('V') + 'WAVEfmt '.b +
      [16, 1, 1, 8_000, 16_000, 2, 16].pack('VvvVVvv') + 'data'.b + [pcm.bytesize].pack('V') + pcm
  end
  let(:pabx) { instance_double(Pabx::Provider, recording: { body: audio, content_type: 'audio/wav' }) }

  before { allow(Pabx::Provider).to receive(:new).with(integration).and_return(pabx) }

  def consume
    source.with_audio { |download| { bytes: download.tempfile.read, file: download.tempfile, type: download.content_type } }
  end

  it 'uses the actual native call, last attendant and immutable external identifiers without inventing a source URL' do
    expect(source.metadata).to include(account_id: account.id, user_id: actor.id, call_id: record.external_unique_id,
                                        agente: actor.name, ramal: record.extension)
    expect(source.provenance).to include('recording_id' => record.id.to_s, 'call_session_id' => source_call.id.to_s,
                                          'provider' => Pabx::Settings::PROVIDER, 'unit_id' => unit.id.to_s)
    expect(source.provenance.to_json).not_to include(record.recording_reference, 'synthetic-password')
  end

  it 'yields exact native binary bytes in an owned file and records their actual analysis read' do
    result = consume
    expect(result[:bytes]).to eq(audio)
    expect(result[:type]).to be_in(%w[audio/wav audio/x-wav])
    expect(result[:file]).to be_closed
    expect(pabx).to have_received(:recording).with(record).once
    audit = Audited.audit_class.where(auditable: record, user: actor).order(:id).last
    expect(audit.audited_changes).to include('operation' => 'analysis_source', 'call_session_id' => source_call.id.to_s)
  end

  it 'rejects a missing owned consumer before provider I/O' do
    expect { source.with_audio }.to raise_error(ArgumentError)
    expect(pabx).not_to have_received(:recording)
  end

  it 'refuses provider I/O inside an enclosing native transaction without weakening its authority checks' do
    source
    ApplicationRecord.transaction do
      expect { consume }.to raise_error(JrcContactCenter::OperationError, 'native_recording_requires_independent_transaction')
    end
    expect(pabx).not_to have_received(:recording)
  end

  it 'requires the independent recordings listen permission before provider I/O' do
    role.update!(permissions: ['jrc_contact_center_view', 'jrc_contact_center_recordings_view'])
    expect { consume }.to raise_error(Pundit::NotAuthorizedError)
    expect(pabx).not_to have_received(:recording)
  end

  it 'does not infer listen permission from administrator role after a restrictive custom profile is applied' do
    member.update!(role: :administrator)
    role.update!(permissions: ['jrc_contact_center_view', 'jrc_contact_center_recordings_view'])
    expect { consume }.to raise_error(Pundit::NotAuthorizedError)
    expect(pabx).not_to have_received(:recording)
  end

  it 'rejects revoked listen authority after provider I/O before yielding private bytes' do
    source
    allow(pabx).to receive(:recording) do
      role.update!(permissions: ['jrc_contact_center_view', 'jrc_contact_center_recordings_view'])
      { body: audio, content_type: 'audio/wav' }
    end
    expect { consume }.to raise_error(Pundit::NotAuthorizedError)
    expect(pabx).to have_received(:recording).once
  end

  it 'rejects a changed native recording reference instead of analysing bytes from the old source' do
    source
    allow(pabx).to receive(:recording) do
      record.update!(recording_reference: '/var/spool/asterisk/monitor/8/synthetic-changed.wav', synced_at: Time.current + 1.second)
      { body: audio, content_type: 'audio/wav' }
    end
    expect { consume }.to raise_error(JrcContactCenter::OperationError, 'quality_analysis_source_changed')
  end

  it 'rejects corporate coverage revoked while the native provider read is in progress' do
    source
    allow(pabx).to receive(:recording) do
      account.jrc_crm_user_business_units.where(user: actor).update_all(active: false)
      { body: audio, content_type: 'audio/wav' }
    end
    expect { consume }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it 'does not transfer the original actor binding to a newly assigned eligible membership owner' do
    source
    allow(pabx).to receive(:recording) do
      reassign_native_quality_member!
      { body: audio, content_type: 'audio/wav' }
    end
    expect { consume }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'rejects a foreign account recording even when the external identifier and extension match' do
    foreign = record.dup
    foreign.account = create(:account)
    foreign.save!
    expect { described_class.new(account: account, member: member, recording_id: foreign.id) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(pabx).not_to have_received(:recording)
  end

  it 'preserves the existing bounded processor input instead of accepting oversized native bytes' do
    stub_const('JrcVoiceQuality::Processor::MAX_AUDIO_BYTES', 64)
    expect { consume }.to raise_error(JrcVoiceQuality::RecordingError) { |error| expect(error.code).to eq(:recording_too_large) }
    expect(pabx).to have_received(:recording).once
  end

  it 'rejects an unsupported binary body despite an audio header claim' do
    allow(pabx).to receive(:recording).and_return(body: 'SYNTHETIC plain text', content_type: 'audio/wav')
    expect { consume }.to raise_error(JrcVoiceQuality::RecordingError) { |error| expect(error.code).to eq(:unsupported_audio) }
  end

  it 'does not treat an ongoing call as a confirmed ending source' do
    source_call.update!(status: 'connected', ended_at: nil)
    expect { consume }.to raise_error(JrcContactCenter::OperationError, 'nico_call_not_ended')
    expect(pabx).not_to have_received(:recording)
  end

  it 'preserves an additional ending authority refusal before any provider read' do
    denied = proc { |_native_record, _native_call| false }
    expect { described_class.new(account: account, member: member, recording_id: record.id, guard: denied) }
      .to raise_error(Pundit::NotAuthorizedError)
    expect(pabx).not_to have_received(:recording)
  end
end
