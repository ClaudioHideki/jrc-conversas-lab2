class Pabx::Sync
  MAX_PAGES = 20
  MAX_SECONDS = 60

  def initialize(integration)
    @integration = integration
  end

  def call
    failure = nil
    result = @integration.with_lock(requires_new: true) do
      settings = Pabx::Settings.new(@integration)
      next unless settings.sync_enabled?

      begin
        @integration.class.transaction(requires_new: true) do
          now = Time.current
          start = window_start(settings, now)
          finish = [now, start + settings.value('window_days', 7).days].min
          provider = Pabx::Provider.new(@integration)
          provider.verify_scope!
          count = import_pages(provider, settings, start, finish)
          completed = Time.current.iso8601
          @integration.update!(pabx_sync_state: @integration.pabx_sync_state.merge(
            'cursor' => finish.iso8601, 'last_success_at' => completed, 'last_attempt_at' => completed,
            'last_error' => nil, 'queued_at' => nil, 'imported' => count
          ))
          count
        end
      rescue Pabx::Error, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => error
        failure = error.is_a?(Pabx::Error) ? error : Pabx::Error.new('PERSISTENCE_FAILED')
        @integration.reload.update!(pabx_sync_state: @integration.pabx_sync_state.merge('last_error' => failure.code,
                                  'last_attempt_at' => Time.current.iso8601, 'queued_at' => nil))
        nil
      end
    end
    raise failure, cause: nil if failure

    result
  end

  private

  def window_start(settings, finish)
    cursor = @integration.pabx_sync_state['cursor']
    floor = finish - settings.value('window_days', 7).days
    return floor if cursor.nil?
    raise Pabx::Error, 'INVALID_CURSOR' unless cursor.is_a?(String)
    value = Time.iso8601(cursor)
    raise Pabx::Error, 'INVALID_CURSOR' if value > finish

    value - settings.value('overlap_seconds', 120).seconds
  rescue ArgumentError
    raise Pabx::Error, 'INVALID_CURSOR', cause: nil
  end

  def import_pages(provider, settings, start, finish)
    seen = Set.new
    expected = nil
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + MAX_SECONDS
    1.upto(MAX_PAGES) do |page|
      check_time!(deadline)
      result = provider.call_history(from: start, to: finish, page: page)
      check_time!(deadline)
      expected ||= result.values_at(:total, :last_page)
      check_page!(result, expected, page)
      rows = result.fetch(:rows)
      check_size!(rows.size, settings.value('cdr_page_size', 20), seen.size, result[:total])
      import_rows(rows, seen, deadline, settings)
      return seen.size if complete?(page, expected, seen.size)
    end
    raise Pabx::Error, 'PAGE_LIMIT_EXCEEDED'
  end

  def check_time!(deadline)
    raise Pabx::Error, 'TIME_LIMIT_EXCEEDED' if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
  end

  def check_page!(result, expected, page)
    raise Pabx::Error, 'INVALID_PAGINATION' unless result.values_at(:total, :last_page) == expected
    raise Pabx::Error, 'INVALID_PAGINATION' if result[:current_page] && result[:current_page] != page
  end

  def check_size!(size, limit, count, total)
    raise Pabx::Error, 'INVALID_PAGINATION' if size.zero? && count < total
    raise Pabx::Error, 'INVALID_PAGINATION' if count + size > total || size > limit
  end

  def import_rows(rows, seen, deadline, settings)
    rows.each do |row|
      check_time!(deadline)
      raise Pabx::Error, 'REPEATED_PAGE' unless seen.add?(row.fetch(:external_unique_id))

      persist(settings, row)
    end
  end

  def complete?(page, expected, count)
    total, last = expected
    raise Pabx::Error, 'INVALID_PAGINATION' if last && ((page == last) != (count == total))

    count == total
  end

  def persist(settings, row)
    record = TelephonyCallRecord.find_or_initialize_by(account_id: @integration.account_id, provider: Pabx::Settings::PROVIDER,
                                                      external_tenant: settings.data.fetch('expected_tenant').to_s,
                                                      external_unique_id: row.fetch(:external_unique_id))
    record.assign_attributes(row.merge(synced_at: Time.current))
    record.save!
  end
end
