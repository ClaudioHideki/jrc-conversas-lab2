# frozen_string_literal: true

class JrcBemtevi::Synchronization
  MAX_RUN_AGE = 24.hours
  PERIODIC_INTERVAL = 24.hours
  RETRY_INTERVAL = 1.hour
  RETRYABLE_ERRORS = %w[unavailable rate_limited queue_unavailable].freeze

  def initialize(integration)
    @integration = integration
  end

  def enqueue!(automatic: false)
    run_id = SecureRandom.uuid
    @integration.with_lock do
      return false unless @integration.enabled? && @integration.eligible?
      return false if @integration.sync_state.in?(%w[queued running]) && @integration.requested_at&.>(MAX_RUN_AGE.ago)
      return false if automatic && !scheduled?

      set_state!('queued', run_id: run_id, requested_at: Time.current, sync_error: nil, sync_error_source: nil)
    end
    job = JrcBemtevi::SynchronizeJob.perform_later(@integration.id, run_id)
    return true if job

    fail_run(run_id, 'queue_unavailable')
    false
  rescue ActiveJob::EnqueueError, RedisClient::Error
    fail_run(run_id, 'queue_unavailable')
    false
  end

  def perform(run_id)
    return unless claim(run_id)

    rows = JrcBemtevi::Snapshot.new(JrcBemtevi::Client.new(@integration), radius_agent_code: @integration.radius_agent_code).call
    publish(run_id, rows)
  rescue JrcBemtevi::Client::Error => e
    fail_run(run_id, e.message, source: e.source)
  rescue StandardError => e
    Rails.logger.error("Bemtevi sync failed for integration #{@integration.id} (#{e.class.name})")
    fail_run(run_id, 'sync_failed')
  end

  private

  def scheduled?
    return false unless @integration.automatic_sync?

    last = [@integration.synced_at, @integration.requested_at].compact.max
    if @integration.sync_state == 'failed'
      return RETRYABLE_ERRORS.include?(@integration.sync_error) && (!last || last <= RETRY_INTERVAL.ago)
    end

    !last || last <= PERIODIC_INTERVAL.ago
  end

  def claim(run_id)
    @integration.with_lock do
      return false unless @integration.run_id == run_id && @integration.sync_state == 'queued'

      unless @integration.enabled? && @integration.eligible?
        set_state!('failed', sync_error: 'invalid_configuration')
        return false
      end
      set_state!('running')
    end
  end

  def publish(run_id, rows)
    @integration.with_lock do
      return unless @integration.run_id == run_id && @integration.sync_state == 'running'

      raise JrcBemtevi::Client::Error, 'invalid_configuration' unless @integration.enabled? && @integration.eligible?

      matches = company_matches
      duplicates = rows.filter_map { |row| row[:cnpj] }.tally
      rows.each_slice(250) do |batch|
        records = batch.map do |row|
          company, state = link(row[:cnpj], matches, duplicates)
          row.merge(integration_id: @integration.id, company_id: company, link_state: state, run_id: run_id)
        end
        JrcBemtevi::Customer.upsert_all(records, unique_by: :index_jrc_bemtevi_customers_on_code)
      end
      @integration.customers.where.not(run_id: run_id).delete_all
      set_state!('succeeded', synced_at: Time.current, sync_error: nil)
    end
  end

  def company_matches
    matches = Hash.new { |hash, key| hash[key] = [] }
    @integration.account.master_companies.where.not(person_kind: 'individual').where.not(tax_id: nil)
                .in_batches do |batch|
      batch.pluck(:id, :tax_id, :active, :relationship_type).each do |id, tax_id, active, relationship|
        normalized = JrcCustomers::TaxIdentifier.normalize(tax_id)
        matches[normalized] << [id, active && relationship != 'internal']
      end
    end
    matches
  end

  def link(cnpj, matches, duplicates)
    return [nil, 'missing_cnpj'] unless cnpj
    return [nil, 'duplicate_cnpj'] if duplicates.fetch(cnpj) > 1 || matches[cnpj].many?

    id, eligible = matches[cnpj].first
    eligible ? [id, 'linked'] : [nil, 'missing_company']
  end

  def fail_run(run_id, code, source: nil)
    @integration.with_lock do
      return unless @integration.run_id == run_id && @integration.sync_state.in?(%w[queued running])

      set_state!('failed', sync_error: code, sync_error_source: source)
    end
  end

  def set_state!(state, **changes)
    @integration.update_columns(sync_state: state, updated_at: Time.current, **changes)
  end
end
