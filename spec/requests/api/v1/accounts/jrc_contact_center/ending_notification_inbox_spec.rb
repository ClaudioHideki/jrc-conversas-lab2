# frozen_string_literal: true

require 'rails_helper'

# Existing native inbox API, real authentication, native target policies and
# committed PostgreSQL. No external email/push/provider acceptance is claimed.
RSpec.describe 'Current authorized native ending notification inbox', type: :request do
  self.use_transactional_tests = false
  include_context 'with an owned native ending notification effect'

  let(:recipient_headers) { recipient_user.create_new_auth_token }
  let(:inbox_path) { "/api/v1/accounts/#{account.id}/notifications" }
  let(:notice) do
    result = JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: account, delivery_id: delivery.id).call
    Notification.where(account: account, id: result.notification_id).sole
  end

  it 'returns only the closed native route payload to the actual authorized owner' do
    notice
    get inbox_path, headers: recipient_headers, as: :json
    data = response.parsed_body.fetch('data')
    row = data.fetch('payload').sole
    expect(response).to have_http_status(:ok)
    expect(data.fetch('meta').values_at('count', 'unread_count')).to eq([1, 1])
    expect(row.values_at('id', 'notification_type')).to eq([notice.id, 'contact_center_ending_action'])
    expect(row.fetch('primary_actor')).to eq('id' => delivery.execution_id, 'account_id' => account.id, 'meta' => {})
    expect(row.fetch('meta')).to eq('origin' => 'native_ending_action', 'ending_target' => {
                                      'kind' => 'project_task', 'id' => attempt.execution.target_id.to_s,
                                      'project_id' => JrcProjects::Task.where(account: account).sole.project_id.to_s
                                    })
    expect(response.body).not_to include('SYNTHETIC', 'private_definition', 'recipient_account_user_id')
  end

  it 'removes a previously valid notice from page and count when native recipient access is withdrawn' do
    notice
    recipient.update!(jrc_projects_enabled: false)
    get inbox_path, headers: recipient_headers, as: :json
    data = response.parsed_body.fetch('data')
    expect(response).to have_http_status(:ok)
    expect(data.fetch('payload')).to eq([])
    expect(data.fetch('meta').values_at('count', 'unread_count')).to eq([0, 0])
    expect(notice.reload.push_event_data).to eq({})
    expect(notice.visible_to_user?).to be(false)
    expect(delivery.reload.state).to eq('delivered')
  end

  it 'does not list the recipient notice for another administrator of the same account' do
    notice
    get inbox_path, headers: actor.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('data').fetch('payload')).to eq([])
    expect(notice.reload.read_at).to be_nil
    expect(delivery.reload.state).to eq('delivered')
  end

  it 'uses the existing read API with the same closed authorized payload and leaves the success receipt intact' do
    identifier = notice.id
    patch "#{inbox_path}/#{identifier}", headers: recipient_headers, params: { read_at: true }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('id')).to eq(identifier)
    expect(response.parsed_body.fetch('meta').fetch('origin')).to eq('native_ending_action')
    expect(response.body).not_to include('SYNTHETIC', 'private_definition', 'recipient_account_user_id')
    expect(notice.reload.read_at).to be_present
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['delivered', 1])
  end

  it 'refuses a cached notice read after revocation without rewriting delivery or disclosing the native record' do
    identifier = notice.id
    recipient.update!(jrc_projects_enabled: false)
    patch "#{inbox_path}/#{identifier}", headers: recipient_headers, params: { read_at: true }, as: :json
    expect(response).to have_http_status(:not_found)
    expect(notice.reload.read_at).to be_nil
    expect(delivery.reload.state).to eq('delivered')
    expect(response.body).not_to include('SYNTHETIC', 'private_definition', 'ending_target')
  end

  it 'does not let another administrator use the native read-all actor selector as access to this notice' do
    notice
    post "#{inbox_path}/read_all", headers: actor.create_new_auth_token,
                                   params: { primary_actor_type: notice.primary_actor_type, primary_actor_id: notice.primary_actor_id }, as: :json
    expect(response).to have_http_status(:not_found)
    expect(notice.reload.read_at).to be_nil
    expect(delivery.reload.state).to eq('delivered')
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'does not mark a currently hidden notice read through unfiltered native read-all' do
    notice
    recipient.update!(jrc_projects_enabled: false)
    post "#{inbox_path}/read_all", headers: recipient_headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(notice.reload.read_at).to be_nil
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['delivered', 1])
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  # The recording-source HTTP boundary has its own request specs. These cases
  # prove the projection using committed native effects and current target ACLs.
  context 'with a read-only recording automation projection' do
    let(:timeline) { JrcContactCenter::RecordingActionTimeline.new(account: account, member: member, source: 'automations') }
    let(:history_row) { JrcContactCenter::EndingActions::DestinationAttemptProjection.new(member: member).call(attempt.reload) }

    it 'retains actual delivery state and time without creating another destination or notice' do
      notice
      previous = [Notification.where(account: account).count, JrcProjects::Task.where(account: account).count, delivery.reload.attributes]
      row = timeline.send(:automation_event, history_row)
      expect(row.fetch(:execution_id)).to eq(delivery.execution_id.to_s)
      expect(row.fetch(:notification)).to include(id: delivery.id.to_s, state: 'delivered', review: nil,
                                                  delivered_at: delivery.delivered_at.iso8601)
      expect(row.fetch(:notification).keys).to contain_exactly(:id, :state, :result_code, :attempt_count,
                                                               :last_attempted_at, :delivered_at, :review)
      current = [Notification.where(account: account).count, JrcProjects::Task.where(account: account).count, delivery.reload.attributes]
      expect(current).to eq(previous)
    end

    it 'withholds notification state after native target access is revoked even for a previously authorized history row' do
      notice
      row = history_row
      timeline
      member.update!(role: :agent, jrc_projects_enabled: false)
      hidden = timeline.send(:automation_event, row)
      expect(hidden.values_at(:target, :current)).to eq([nil, nil])
      expect(hidden).not_to have_key(:notification)
      expect(hidden).not_to have_key(:execution_id)
      expect(delivery.reload.state).to eq('delivered')
      expect(JrcProjects::Task.where(account: account).count).to eq(1)
    end
  end

  # Actual committed delivery/audit services. Recording/provider HTTP access
  # remains a separate boundary, not something these service calls can prove.
  context 'with chronological native notification events' do
    let(:notification_history) do
      JrcContactCenter::RecordingNotificationTimeline.new(account: account, member: member, record: nil, call: source_call, page: 1)
    end

    def execute_notice
      JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: account, delivery_id: delivery.id).call
    end

    def review_notice_retry
      review = JrcContactCenter::EndingActions::NativeNotificationProjection.new(member: member).call(delivery.execution).fetch(:review)
      JrcContactCenter::EndingActions::RequestNativeNotificationRetry.new(
        account: account, member: member, qualification_id: qualification.id, delivery_id: delivery.id,
        review: review.deep_stringify_keys
      ).call
    end

    it 'keeps real blocked reviewed and delivered events instead of rewriting them to the current receipt state' do
      delivery
      recipient.update!(jrc_projects_enabled: false)
      execute_notice
      recipient.update!(jrc_projects_enabled: true)
      review_notice_retry
      execute_notice
      result = notification_history.call
      items = result.fetch(:items)
      expect(items.pluck(:notification_state)).to eq(%w[delivered pending blocked])
      expect(result.fetch(:meta)).to eq(page: 1, per_page: 20, total: 3, pages: 1)
      expect(items.map { |row| row.fetch(:actor).fetch(:id) }.uniq).to eq([actor.id.to_s])
      expect(items.pluck(:id).uniq.size).to eq(3)
      items.each do |row|
        audit = Audited.audit_class.find(row.fetch(:id).delete_prefix('notice:'))
        expect(row.fetch(:occurred_at)).to eq(audit.created_at.iso8601(6))
      end
      counts = [JrcProjects::Task.where(account: account).count, JrcContactCenter::EndingDestinationExecution.where(account: account).count,
                Notification.where(account: account, notification_type: :contact_center_ending_action).count]
      expect(counts).to eq([1, 1, 1])
      expect([delivery.reload.state, delivery.attempt_count]).to eq(['delivered', 2])
    end

    it 'counts and pages more than twenty actual reviewed attempts without replaying the destination' do
      delivery
      recipient.update!(jrc_projects_enabled: false)
      execute_notice
      10.times do
        recipient.update!(jrc_projects_enabled: true)
        review_notice_retry
        recipient.update!(jrc_projects_enabled: false)
        execute_notice
      end
      first = notification_history.call
      second = JrcContactCenter::RecordingNotificationTimeline.new(account: account, member: member, record: nil, call: source_call, page: 2).call
      expect(first.fetch(:meta)).to eq(page: 1, per_page: 20, total: 21, pages: 2)
      expect(first.fetch(:items).size).to eq(20)
      expect(second.fetch(:items).size).to eq(1)
      expect(first.fetch(:items).pluck(:id) & second.fetch(:items).pluck(:id)).to be_empty
      expect([delivery.reload.state, delivery.attempt_count]).to eq(['blocked', 11])
      expect(JrcProjects::Task.where(account: account).count).to eq(1)
    end

    it 'removes private target notification events from both counts and rows after current native access is withdrawn' do
      notice
      expect(notification_history.call.fetch(:meta).fetch(:total)).to eq(1)
      JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: member, active: true, role: 'agent', priority: 1)
      member.update!(role: :agent, jrc_projects_enabled: false)
      access = JrcContactCenter::AccessScope.new(user_context: { account: account, account_user: member, user: actor })
      expect(access.call_sessions.find(source_call.id)).to eq(source_call)
      result = notification_history.call
      expect(result.fetch(:items)).to be_empty
      expect(result.fetch(:meta)).to eq(page: 1, per_page: 20, total: 0, pages: 0)
      expect(delivery.reload.state).to eq('delivered')
      expect(JrcProjects::Task.where(account: account).count).to eq(1)
    end

    it 'refuses missing current attendance authority instead of inventing an empty successful source' do
      notice
      JrcContactCenter::AccessGrant.find_by!(account: account, account_user: member).update!(eligible: false)
      expect { notification_history.call }.to raise_error(Pundit::NotAuthorizedError)
      expect(delivery.reload.state).to eq('delivered')
    end

    it 'refuses a foreign enabled account even when the supplied original member is an administrator' do
      notice
      other = create(:account)
      other.enable_features!('jrc_contact_center', 'jrc_projects')
      source = JrcContactCenter::RecordingNotificationTimeline.new(account: other, member: member, record: nil, call: source_call, page: 1)
      expect { source.call }.to raise_error(Pundit::NotAuthorizedError)
      expect(delivery.reload.state).to eq('delivered')
    end
  end
end
