# frozen_string_literal: true

class JrcServiceDesk::AssetFields
  REFERENCE_TYPES = %w[user_reference company_reference team_reference unit_reference].freeze
  TYPES = (%w[text long_text integer decimal money date datetime boolean select multi_select email phone url] + REFERENCE_TYPES + %w[attachment]).freeze
  FLAGS = %w[active required listed searchable filterable importable exportable].freeze
  ATTRIBUTES = (%w[key name type description help group default options] + FLAGS).freeze
  SENSITIVE = /(?:senha|password|passcode|secret|token|credencial|credential|(^|_)pin(_|$))/i

  def initialize(definitions)
    @definitions = definitions
  end

  def validate!
    raise ArgumentError unless @definitions.is_a?(Array) && @definitions.length <= 100

    keys = @definitions.map do |definition|
      field = JrcServiceDesk::Input.attributes(definition, ATTRIBUTES)
      key = field.fetch('key')
      name = field.fetch('name')
      raise ArgumentError unless key.is_a?(String) && key.match?(/\A[a-z][a-z0-9_]{0,63}\z/)
      raise ArgumentError unless name.is_a?(String) && name.present? && name.size <= 100
      raise ArgumentError if [key, I18n.transliterate(name)].any? { |value| value.match?(SENSITIVE) }
      raise ArgumentError unless TYPES.include?(field['type']) && FLAGS.all? { |flag| [nil, false, true].include?(field[flag]) }
      raise ArgumentError unless %w[description help group].all? { |text| field[text].nil? || (field[text].is_a?(String) && field[text].size <= 400) }

      if REFERENCE_TYPES.include?(field['type']) && (field['importable'] || !missing?(field['default']))
        raise ArgumentError, 'References must be selected on the equipment form'
      end
      if field['type'] == 'attachment' && (FLAGS.excluding('active').any? { |flag| field[flag] } || !missing?(field['default']))
        raise ArgumentError, 'Attachments use the protected upload operation'
      end
      validate_options!(field)
      validate_value!(field, field['default']) if field.key?('default') && !missing?(field['default'])
      key
    end
    raise ArgumentError unless keys.uniq == keys
  rescue KeyError
    raise ArgumentError, 'Missing asset field definition attribute'
  end

  def merge(existing, changes, creating:)
    raise ArgumentError unless changes.is_a?(Hash)

    active = @definitions.reject { |field| field['active'] == false }.index_by { |field| field.fetch('key') }
    raise ArgumentError unless (changes.keys - active.keys).empty?

    result = existing.merge(changes)
    active.each do |key, field|
      result[key] = field['default'] if creating && !result.key?(key) && field.key?('default')
      value = result[key]
      if missing?(value)
        raise ArgumentError, 'Required asset field' if field['required'] && (creating || changes.key?(key))
        next
      end
      validate_value!(field, value) if creating || changes.key?(key)
    end
    result
  end

  private

  def missing?(value)
    value.nil? || value == '' || value == []
  end

  def validate_options!(field)
    return unless %w[select multi_select].include?(field['type'])

    options = field['options']
    raise ArgumentError unless options.is_a?(Array) && options.size.between?(1, 100) &&
                               options.uniq == options && options.all? { |value| value.is_a?(String) && value.present? && value.size <= 120 }
  end

  def validate_value!(field, value)
    valid = case field.fetch('type')
            when 'boolean' then [true, false].include?(value)
            when 'integer' then value.is_a?(Integer)
            when 'decimal', 'money' then value.is_a?(Numeric) && value.finite?
            when 'select' then field.fetch('options').include?(value)
            when 'multi_select' then value.is_a?(Array) && value.uniq == value && (value - field.fetch('options')).empty?
            when 'attachment' then false
            when *REFERENCE_TYPES then value.is_a?(String) && value.match?(/\A[1-9]\d{0,18}\z/)
            else valid_text?(field['type'], value)
            end
    raise ArgumentError, 'Invalid asset field value' unless valid
  end

  def valid_text?(type, value)
    return false unless value.is_a?(String) && value.size <= (type == 'long_text' ? 4000 : 400)

    case type
    when 'date' then value.match?(/\A\d{4}-\d{2}-\d{2}\z/) && Date.iso8601(value)
    when 'datetime' then Time.iso8601(value)
    when 'email' then URI::MailTo::EMAIL_REGEXP.match?(value)
    when 'phone' then value.match?(/\A[+\d() .-]{5,32}\z/)
    when 'url' then URI.parse(value).is_a?(URI::HTTP) && URI.parse(value).host.present?
    else true
    end
  rescue URI::InvalidURIError
    false
  end
end
