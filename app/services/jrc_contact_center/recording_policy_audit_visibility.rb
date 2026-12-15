# frozen_string_literal: true

# Keep immutable audit data intact; only the authorized response projection is filtered.
class JrcContactCenter::RecordingPolicyAuditVisibility
  KEY = JrcContactCenter::RecordingPolicyDraft::KEY

  def initialize(context:)
    @context = context
  end

  def call(attributes)
    omitted = []
    visible = attributes.deep_dup
    visible.each do |snapshot|
      next unless snapshot.is_a?(Hash)

      settings = snapshot['settings']
      next unless settings.is_a?(Hash)

      definition = settings[KEY]
      next unless definition.is_a?(Hash) && definition['schema_version'] == 4
      next if accessible?(definition)

      settings.delete(KEY)
      omitted << "settings.#{KEY}"
    end
    [visible, omitted.uniq]
  end

  private

  def valid_row?(row)
    row.is_a?(Hash) && row['criteria'].is_a?(Hash) && row['criteria']['company_ids'].is_a?(Array)
  end

  def company_ids(definition)
    rows = definition.fetch('policies')
    raise ArgumentError unless rows.is_a?(Array) && rows.all? { |row| valid_row?(row) }

    rows.flat_map { |row| row.fetch('criteria').fetch('company_ids') }.map { |id| JrcServiceDesk::Input.id(id) }.uniq
  end

  def accessible?(definition)
    ids = company_ids(definition)
    return true if ids.empty?
    return false unless @context

    JrcContactCenter::RecordingPolicyCompanies.new(context: @context).records(ids)
    true
  rescue KeyError, ArgumentError, Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound
    false
  end
end
