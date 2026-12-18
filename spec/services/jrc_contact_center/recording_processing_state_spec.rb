# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::RecordingProcessingState, :pabx do
  include_context 'with native authorized quality processing state'

  let(:service) { described_class.new(account: account, member: member, actor_id: actor.id) }

  it 'returns a canonical native recording identity and only an explicit source state without creating work' do
    allow(processing_reader).to receive(:call).with(account_id: account.id, call_id: record.external_unique_id).and_return('processando')
    expect(service.call(record.id) { |state, id| [state, id] }).to eq(['processando', record.id.to_s])
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
    expect(provider).not_to have_received(:find_analysis)
  end

  it 'does not call the source when current listening access is denied' do
    role.update!(permissions: recording_rights - ['jrc_contact_center_recordings_listen'])
    expect(processing_reader).not_to receive(:call)
    expect { service.call(record.id) { raise 'Unauthorized state' } }.to raise_error(Pundit::NotAuthorizedError)
    role.update!(permissions: recording_rights)
    wrong_actor = described_class.new(account: account, member: member, actor_id: actor.id + 1)
    expect { wrong_actor.call(record.id) { raise 'Wrong actor state' } }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'revalidates native listening authority after the source read' do
    allow(processing_reader).to receive(:call) do
      role.update!(permissions: recording_rights - ['jrc_contact_center_recordings_listen'])
      'erro'
    end
    expect { service.call(record.id) { raise 'Revoked source state' } }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'revalidates corporate coverage after the source read' do
    allow(processing_reader).to receive(:call) do
      account.jrc_crm_user_business_units.where(user: actor).sole.update!(active: false)
      'processando'
    end
    expect { service.call(record.id) { raise 'Unscoped source state' } }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it 'refuses recording or connection changes without rendering the former source state' do
    allow(processing_reader).to receive(:call) do
      record.update!(recording_reference: '/var/spool/asterisk/monitor/8/synthetic-replaced.wav')
      'erro'
    end
    expect { service.call(record.id) { raise 'Changed source state' } }
      .to raise_error(JrcContactCenter::OperationError, 'quality_analysis_source_changed')
    allow(processing_reader).to receive(:call) do
      integration.update!(pabx_password: 'synthetic-replaced-password')
      'erro'
    end
    expect { service.call(record.id) { raise 'Changed connection state' } }
      .to raise_error(JrcContactCenter::OperationError, 'quality_analysis_source_changed')
  end

  it 'binds the authenticated actor independently of a reassigned currently eligible native membership' do
    allow(processing_reader).to receive(:call) do
      reassign_native_quality_member!
      'processando'
    end
    expect { service.call(record.id) { raise 'Reassigned source state' } }.to raise_error(Pundit::NotAuthorizedError)
  end
end
