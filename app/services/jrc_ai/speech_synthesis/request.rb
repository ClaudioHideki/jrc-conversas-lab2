# frozen_string_literal: true

# Typed synthesis input. Model, host, account and credentials never come from this body.
class JrcAi::SpeechSynthesis::Request
  def initialize(configuration:)
    @configuration = configuration
  end

  def call(value)
    validate_input!(value)

    result = { model: @configuration.model, input: value.fetch('text'), voice: value.fetch('voice'),
               speed: value.fetch('speed'), response_format: 'wav' }
    result[:instructions] = value['instructions'] if value['instructions'].present?
    result
  end

  private

  def validate_input!(value)
    invalid! unless value.is_a?(Hash) && value.keys.all?(String)
    invalid! unless (value.keys - %w[text voice speed instructions]).empty?
    invalid! unless text?(value['text']) && @configuration.voices.include?(value['voice'])
    invalid! unless speed?(value['speed'])
    validate_instructions!(value['instructions'])
  end

  def text?(value)
    value.is_a?(String) && value.valid_encoding? && value.strip.present? && value.exclude?("\u0000") && value.length <= 4096
  end

  def speed?(value)
    (value.is_a?(Integer) || value.is_a?(Float)) && value.finite? && value.between?(0.25, 4.0)
  end

  def validate_instructions!(value)
    return if value.nil? || value == ''

    invalid! unless @configuration.instructions? && text?(value)
  end

  def invalid!
    raise JrcAi::SpeechSynthesis::Error, :speech_input_invalid
  end
end
