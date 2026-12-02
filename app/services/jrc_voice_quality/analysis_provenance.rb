# frozen_string_literal: true

# Informational model provenance only; never permission or execution authority.
# The model comes from the response envelope, not generated analysis content.
class JrcVoiceQuality::AnalysisProvenance
  KEY = 'jrc_voice_analysis_source'
  FIELDS = %w[schema_version origin model].freeze

  def self.attach!(analysis:, response:)
    analysis.delete(KEY)
    model = response['model']
    return analysis unless model_name?(model)

    analysis[KEY] = { 'schema_version' => 1, 'origin' => 'provider_response', 'model' => model }
    analysis
  end

  def self.from_analysis(analysis)
    source = analysis[KEY]
    return unless source.is_a?(Hash) && (source.keys - FIELDS).empty?
    return unless source['schema_version'] == 1 && source['origin'] == 'provider_response' && model_name?(source['model'])

    source['model']
  end

  def self.model_name?(model)
    model.is_a?(String) && model.valid_encoding? && model.length.between?(1, 255) &&
      model.match?(%r{\A[A-Za-z0-9][A-Za-z0-9._:/-]*\z}) && !model.include?('://')
  end
  private_class_method :model_name?
end
