# frozen_string_literal: true

require 'rails_helper'

# Actual authenticated requests and committed native PostgreSQL. No provider
# calls; enqueue uses the explicitly synthetic test adapter in the shared setup.
RSpec.describe 'Original-agent native ending notification recovery', type: :request do
  self.use_transactional_tests = false
  include_context 'with an owned native ending notification effect'

  let(:headers) { actor.create_new_auth_token }
  let(:endpoint) do
    "/api/v1/accounts/#{account.id}/jrc_contact_center/qualifications/#{qualification.id}/ending_destinations/notifications/#{delivery.id}/retry"
  end

  def reviewed_failure
    delivery
    recipient.update!(jrc_projects_enabled: false)
    JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: account, delivery_id: delivery.id).call
    delivery.reload
    recipient.update!(jrc_projects_enabled: true)
    { expected_execution_id: delivery.execution_id.to_s, expected_lock_version: delivery.lock_version,
      expected_result_code: delivery.result_code }
  end

  it 'records only the explicitly reviewed original-agent notice retry and preserves the successful native effect' do
    review = reviewed_failure
    post endpoint, headers: headers, params: { review: review }, as: :json
    expect(response).to have_http_status(:accepted)
    expect(response.parsed_body.fetch('account_id')).to eq(account.id.to_s)
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['pending', 1])
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
    expect(JrcContactCenter::EndingDestinationAttempt.where(account: account).count).to eq(1)
    JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: account, delivery_id: delivery.id).call
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['delivered', 2])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action).sole.user_id).to eq(recipient_user.id)
  end

  it 'rejects a repeated stale POST without duplicating notice attempts or the original destination' do
    review = reviewed_failure
    post endpoint, headers: headers, params: { review: review }, as: :json
    expect(response).to have_http_status(:accepted)
    revision = delivery.reload.lock_version
    post endpoint, headers: headers, params: { review: review }, as: :json
    expect(response).to have_http_status(:conflict)
    expect([delivery.reload.state, delivery.lock_version, delivery.attempt_count]).to eq(['pending', revision, 1])
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
    expect(JrcContactCenter::EndingDestinationAttempt.where(account: account).count).to eq(1)
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
  end

  it 'does not use the administrator label to impersonate the original agent recovery' do
    review = reviewed_failure
    other = create(:user, :contact_center_eligible, account: account, role: :administrator)
    post endpoint, headers: other.create_new_auth_token, params: { review: review }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['blocked', 1])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'requires the exact current receipt revision rather than trusting a client-selected version' do
    review = reviewed_failure
    review[:expected_lock_version] += 1
    post endpoint, headers: headers, params: { review: review }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('ending_pending_review_changed')
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['blocked', 1])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
  end

  it 'rejects a supplied recipient or actor instead of granting access from JSON fields' do
    review = reviewed_failure.merge(user_id: recipient_user.id)
    post endpoint, headers: headers, params: { review: review }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('invalid_ending_pending_review')
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['blocked', 1])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
  end

  it 'does not let a token from a foreign account recover a known receipt ID' do
    review = reviewed_failure
    foreign = create(:account)
    outsider = create(:user, :contact_center_eligible, account: foreign, role: :administrator)
    post endpoint, headers: outsider.create_new_auth_token, params: { review: review }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['blocked', 1])
    expect(Notification.where(account: foreign)).to be_empty
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
  end

  it 'keeps the old deactivation barrier after reactivation even if the client forges a retryable result code' do
    delivery
    publish_typed_schema_definition('active' => false)
    publish_typed_schema_definition('active' => true)
    JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: account, delivery_id: delivery.id).call
    delivery.reload
    review = { expected_execution_id: delivery.execution_id.to_s, expected_lock_version: delivery.lock_version,
               expected_result_code: 'authorization_denied' }
    post endpoint, headers: headers, params: { review: review }, as: :json
    expect(response).to have_http_status(:conflict)
    expect([delivery.reload.state, delivery.result_code]).to eq(%w[blocked deactivated])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'never retries an already delivered notice or manufactures another successful destination receipt' do
    JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: account, delivery_id: delivery.id).call
    review = { expected_execution_id: delivery.execution_id.to_s, expected_lock_version: delivery.reload.lock_version,
               expected_result_code: 'delivery_failure' }
    post endpoint, headers: headers, params: { review: review }, as: :json
    expect(response).to have_http_status(:conflict)
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['delivered', 1])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action).count).to eq(1)
    expect(JrcContactCenter::EndingDestinationExecution.where(account: account).count).to eq(1)
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end
end
