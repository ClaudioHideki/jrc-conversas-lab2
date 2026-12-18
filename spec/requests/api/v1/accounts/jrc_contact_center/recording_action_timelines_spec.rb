# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Read-only consolidated recording action timeline', :pabx do
  include_context 'with native manual recording task destination'

  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}/action_timeline" }
  let(:headers) { actor.create_new_auth_token }
  let(:writer) { JrcContactCenter::RecordingTaskWrite.new(account: account, member: member) }

  def read_source(source, page: 1)
    get path, headers: headers, params: { source: source, page: page }
  end

  def task_counts
    [JrcProjects::Task.where(account: account).count, JrcContactCenter::RecordingTaskLink.where(account: account).count,
     JrcProjects::AuditEvent.where(account: account).count, JrcContactCenter::Qualification.where(account: account).count]
  end

  it 'projects native creation and reassignment events with current owner/deadline without provider reads or new effects' do
    link = writer.call(record.id, input)
    task = JrcProjects::Task.find(link.task_id)
    transfer_id = SecureRandom.uuid
    JrcProjects::Tasks::Assign.call(account_user: member, task_id: task.id, assignee_id: project_owner.id,
                                    expected_lock_version: task.lock_version, correlation_id: transfer_id)
    before = task_counts
    expect(provider).not_to receive(:find_analysis)
    read_source('tasks')
    body = response.parsed_body
    expected = { 'account_id' => account.id.to_s, 'recording_id' => record.id.to_s,
                 'call_session_id' => source_call.id.to_s, 'call_id' => source_call.external_session_id,
                 'source' => 'tasks', 'coverage' => 'authorized_native_events' }
    expect([response.status, body]).to match([200, include(expected)])
    expect(body.fetch('items').pluck('event_type')).to eq(%w[task_reassigned task_created])
    expect(body.fetch('items').first).to include('correlation_id' => transfer_id,
                                                 'actor' => { 'kind' => 'user', 'id' => actor.id.to_s, 'name' => actor.name })
    body.fetch('items').each do |item|
      expect(item.fetch('current')).to include('status' => 'backlog', 'due_on' => '2026-12-02',
                                               'assignee' => { 'id' => project_owner.id.to_s, 'name' => project_owner.name })
    end
    expect([response.headers.fetch('Cache-Control'), task_counts]).to match([include('private', 'no-store'), before])
    expect(response.body).not_to include('before_data', 'after_data', 'recording_reference', 'original_analysis', 'synthetic-password')
  end

  it 'counts and pages actual authorized events, not task totals or a truncated list' do
    link = writer.call(record.id, input)
    task = JrcProjects::Task.find(link.task_id)
    20.times do
      JrcProjects::AuditEvent.record!(account: account, actor: actor, action: 'projects.task.updated', auditable: task,
                                      before_data: { status: 'backlog' }, after_data: { status: 'backlog' }, correlation_id: SecureRandom.uuid)
    end
    read_source('tasks')
    first = response.parsed_body
    expect(response).to have_http_status(:ok)
    expect(first.fetch('meta')).to eq('page' => 1, 'per_page' => 20, 'total' => 21, 'pages' => 2)
    expect(first.fetch('items').length).to eq(20)
    read_source('tasks', page: 2)
    last = response.parsed_body
    expect(last.fetch('items').length).to eq(1)
    expect(first.fetch('items').pluck('id') & last.fetch('items').pluck('id')).to be_empty
  end

  it 'removes current destination events and totals after Project access is revoked' do
    writer.call(record.id, input)
    project.project_members.where(account: account, user: actor).sole.destroy!
    read_source('tasks')
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to be_empty
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(0)
    expect(response.body).not_to include(input.fetch('task').fetch('title'), project.name)
    role.update!(permissions: role.permissions - ['jrc_projects_task_view'])
    read_source('tasks')
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('items')
  end

  it 'does not select another recording or another account by matching external call text' do
    writer.call(record.id, input)
    foreign = create(:account)
    %w[tasks notifications].each do |source|
      get path.sub("accounts/#{account.id}", "accounts/#{foreign.id}"), headers: headers, params: { source: source }
      expect(response).to have_http_status(:unauthorized)
    end
    other = record.dup
    other.external_unique_id = 'SYNTHETIC-other-recording'
    other.save!
    get path.sub("recordings/#{record.id}", "recordings/#{other.id}"), headers: headers, params: { source: 'tasks' }
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(input.fetch('task').fetch('title'))
  end

  it 'rechecks current source coverage before every source read' do
    writer.call(record.id, input)
    account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
    expect(provider).not_to receive(:find_analysis)
    %w[analysis reviews tasks tickets relationship automations notifications].each do |source|
      read_source(source)
      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).not_to have_key('items')
    end
  end

  it 'identifies the latest Nico snapshot honestly without inventing a date or returning analysis content' do
    read_source('analysis')
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('coverage')).to eq('latest_analysis_only')
    expect(response.parsed_body.fetch('items').sole).to include('event_type' => 'analysis', 'occurred_at' => nil,
                                                                'correlation_id' => analysis.fetch(:id), 'current' => nil)
    expect(response.body).not_to include(analysis.fetch(:texto_transcrito), analysis.fetch(:resumo_conversa), 'payload_completo')
    allow(provider).to receive(:find_analysis).and_raise(JrcVoiceQuality::PersistenceError.new('SYNTHETIC private provider error'))
    read_source('analysis')
    expect([response.status, response.parsed_body.key?('items')]).to eq([503, false])
    expect(response.body).not_to include('SYNTHETIC private provider error')
    read_source('reviews')
    expect(response).to have_http_status(:ok)
  end

  it 'reads an immutable human revision while Nico is unavailable without leaking the reviewed content' do
    snapshot = JrcContactCenter::QualityAnalysisSnapshot.new(analysis: analysis, authorized_call_id: record.external_unique_id)
    values = { 'classification' => 'negative', 'adjusted_summary' => 'SYNTHETIC private correction', 'adjusted_themes' => [],
               'recommendation_ids' => [], 'justification' => 'SYNTHETIC private justification', 'expected_revision' => 0,
               'expected_source_sha256' => snapshot.sha256, 'request_id' => SecureRandom.uuid }
    revision = JrcContactCenter::QualityReviewWrite.new(account: account, member: member).call(record.id, values)
    allow(provider).to receive(:find_analysis).and_raise(JrcVoiceQuality::PersistenceError.new('SYNTHETIC remote outage'))
    expect do
      read_source('reviews')
    end.not_to(change { JrcContactCenter::QualityReviewRevision.where(account: account).count })
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').sole).to include('id' => "review:#{revision.id}", 'event_type' => 'review',
                                                                'correlation_id' => values.fetch('request_id'),
                                                                'actor' => { 'kind' => 'user', 'id' => actor.id.to_s, 'name' => actor.name })
    expect(response.body).not_to include(values.fetch('adjusted_summary'), values.fetch('justification'), 'source_sha256')
  end

  it 'returns a denied automation source without audit/operate grants instead of a fabricated empty success' do
    %w[automations notifications].each do |source|
      read_source(source)
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).not_to have_key('items')
    end
    expect(JrcContactCenter::Qualification.where(account: account)).to be_empty
  end

  it 'rejects malformed source/page, foreign authority filters and GET bodies' do
    invalid = [{ source: 'all' }, { source: ['tasks'] }, { source: 'tasks', page: 0 }, { source: 'tasks', page: 1_000_001 },
               { source: 'tasks', account_id: account.id }, { source: 'tasks', user_id: actor.id }, { source: 'tasks', unit_id: unit.id }]
    invalid.each do |params|
      get path, headers: headers, params: params
      expect(response).to have_http_status(:unprocessable_entity)
    end
    get "#{path}?source=tasks", headers: headers.merge('CONTENT_TYPE' => 'application/json'), params: { page: 1 }.to_json
    expect(response).to have_http_status(:unprocessable_entity)
  end
end
