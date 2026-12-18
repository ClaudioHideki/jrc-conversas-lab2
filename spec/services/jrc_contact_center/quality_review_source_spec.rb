# frozen_string_literal: true

require 'rails_helper'

# Native PostgreSQL authority/origin; only the existing remote Supabase read is substituted.
RSpec.describe JrcContactCenter::QualityReviewSource, :pabx do
  include_context 'with native authorized quality review source'

  let(:service) { described_class.new(account: account, member: member, action: :quality_review) }

  it 'binds only the current native exact recording/call and returns the existing immutable original value inside fresh authority' do
    expect(provider).to receive(:find_analysis).with(account_id: account.id, call_id: record.external_unique_id).and_return(analysis)
    result = service.call(record.id) do |current, call, snapshot|
      expect([current.id, call.id]).to eq([record.id, source_call.id])
      expect(snapshot.data).to include('sentimento_cliente' => 'positivo', 'classificacao_ligacao' => 'excelente', 'nota_final' => 0)
      expect(snapshot.data.fetch('confianca_transcricao')).to be_nil
      expect(snapshot.data).to be_frozen
      expect(snapshot.data.fetch('payload_completo')).not_to have_key('model')
      snapshot.sha256
    end
    expect(result).to match(/\A[0-9a-f]{64}\z/)
  end

  it 'does not call the source or grant review merely because the native member is an administrator' do
    member.update!(role: :administrator)
    role.update!(permissions: recording_rights)
    expect(provider).not_to receive(:find_analysis)
    expect { service.call(record.id) { raise 'Unauthorized callback' } }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'requires listening authority even if the explicit review capability remains stored' do
    role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_quality_review])
    expect(provider).not_to receive(:find_analysis)
    expect { service.call(record.id) { raise 'Unauthorized callback' } }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'revalidates review authority after source I/O before invoking any persistence block' do
    [analysis, nil].each do |source|
      role.update!(permissions: recording_rights + ['jrc_contact_center_quality_review'])
      allow(provider).to receive(:find_analysis) do
        role.update!(permissions: recording_rights)
        source
      end
      expect { service.call(record.id) { raise 'Revoked callback' } }.to raise_error(Pundit::NotAuthorizedError)
    end
  end

  it 'revalidates corporate coverage after source I/O without exposing the returned original text' do
    coverage = account.jrc_crm_user_business_units.where(user: actor).sole
    [analysis, nil].each do |source|
      coverage.update!(active: true)
      allow(provider).to receive(:find_analysis) do
        coverage.update!(active: false)
        source
      end
      expect { service.call(record.id) { raise 'Unscoped callback' } }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  it 'refuses an original analysis for a different provider call instead of rebinding its identity' do
    analysis[:call_id] = 'SYNTHETIC-another-call'
    expect do
      service.call(record.id) { raise 'Wrong-source callback' }
    end.to raise_error(JrcContactCenter::OperationError, 'quality_analysis_source_unavailable')
  end

  it 'reports a changed native recording reference as a conflict after source I/O' do
    allow(provider).to receive(:find_analysis) do
      record.update!(recording_reference: '/var/spool/asterisk/monitor/8/synthetic-replaced.wav')
      analysis
    end
    expect do
      service.call(record.id) { raise 'Changed-source callback' }
    end.to raise_error(JrcContactCenter::OperationError, 'quality_analysis_source_changed')
  end

  it 'reports a changed provider connection as a conflict rather than exposing an old connection response' do
    allow(provider).to receive(:find_analysis) do
      integration.update!(pabx_password: 'synthetic-replaced-password')
      analysis
    end
    expect do
      service.call(record.id) { raise 'Changed-connection callback' }
    end.to raise_error(JrcContactCenter::OperationError, 'quality_analysis_source_changed')
  end

  it 'does not reinterpret an unmapped adapter as the existing native PABX provider' do
    source_call.update!(provider: 'jrc_pabx')
    expect(provider).not_to receive(:find_analysis)
    expect { service.call(record.id) { raise 'Unmapped callback' } }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it 'uses current listening authority for source reads without manufacturing the independent review right' do
    role.update!(permissions: recording_rights)
    reader = described_class.new(account: account, member: member, action: :recordings_listen)
    expect(reader.call(record.id) { |_current, _call, snapshot| snapshot.sha256 }).to match(/\A[0-9a-f]{64}\z/)
    allow(provider).to receive(:find_analysis).and_return(nil)
    expect { reader.call(record.id) { raise 'Absent source callback' } }
      .to raise_error(JrcContactCenter::OperationError, 'quality_analysis_not_available')
    expect { described_class.new(account: account, member: member, action: :administrator) }.to raise_error(ArgumentError)
  end

  %i[recordings_listen quality_review].each do |action|
    it "keeps the original authenticated actor bound during native #{action} source reads after membership reassignment" do
      reader = described_class.new(account: account, member: member, action: action)
      allow(provider).to receive(:find_analysis) do
        reassign_native_quality_member!
        analysis
      end
      expect { reader.call(record.id) { raise 'Different actor source callback' } }.to raise_error(Pundit::NotAuthorizedError)
    end
  end
end
