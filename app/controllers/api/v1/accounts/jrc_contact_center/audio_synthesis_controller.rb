# frozen_string_literal: true

# Read-only capabilities for the existing institutional-audio wizard.
# Configuration authority and current unit coverage never imply an AI-admin grant.
class Api::V1::Accounts::JrcContactCenter::AudioSynthesisController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action -> { response.headers['Cache-Control'] = 'no-store' }
  before_action -> { authorize_contact_center!(:configure?) }

  def configuration
    access = JrcContactCenter::AudioLibraryAccess.new(context: pundit_user)
    descriptor = access.transaction do
      unit = access.unit(params.require(:unit_id))
      JrcAi::SpeechSynthesis::Configuration.new(account: access.account).call.descriptor.merge(unit_id: unit.id.to_s)
    end
    render json: base_payload.merge(item: descriptor, provider_call_performed: false)
  rescue JrcAi::SpeechSynthesis::Error => e
    render json: base_payload.merge(error: e.code), status: :unprocessable_entity
  end
end
