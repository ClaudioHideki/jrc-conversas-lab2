# frozen_string_literal: true

# Reuse the same current recording authority and private response contract.
class Api::V1::Accounts::JrcContactCenter::RecordingAttendantsController < Api::V1::Accounts::JrcContactCenter::RecordingsController
  def index
    with_recording_authority do
      params[:page] = 1 if params[:page].blank?
      relation = current_reader.attendants(params).joins(:user).includes(:user).order('users.name', 'account_users.id')
      payload = list_payload(search_records(relation, fields: ['users.name'])) do |member|
        { id: member.id.to_s, name: member.user.name }
      end
      render json: payload
    end
  rescue ArgumentError
    render_invalid_range
  end
end
