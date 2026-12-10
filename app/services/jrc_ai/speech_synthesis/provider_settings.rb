# frozen_string_literal: true

# Configuration only: no provider request, key exposure, implicit model or grant.
# This writes one explicit voice setting through the existing account provider.
class JrcAi::SpeechSynthesis::ProviderSettings
  COMMENT = 'jrc_ai_institutional_speech_configuration_v1'
  attr_reader :provider

  def self.revision(provider)
    JrcContactCenter::ConfigurationRevision.token(provider)
  end

  def self.capabilities(provider)
    configuration = JrcAi::SpeechSynthesis::Configuration
    available = provider.provider_type == 'openai' && provider.request_base_url == 'https://api.openai.com/v1' &&
                Time.zone.today < configuration::LEGACY_SHUTDOWN_ON
    { configuration_available: available, adapter: available ? 'openai_speech_v1' : nil,
      models: available ? configuration::MODELS.map { |name, instructions| { id: name, instructions_supported: instructions } } : [],
      supported_until: (configuration::LEGACY_SHUTDOWN_ON - 1).iso8601,
      revision: revision(provider), external_capability_homologated: false }
  end

  # General provider edits never enable, replace or remove the separately reviewed voice namespace.
  def self.general_settings(provider, input)
    previous = provider ? provider.settings : {}
    key = 'institutional_speech'
    raise JrcAi::SpeechSynthesis::Error, :speech_configuration_invalid unless input.is_a?(Hash) && previous.is_a?(Hash)

    if input.key?(key) && (!previous.key?(key) || input[key] != previous[key])
      raise JrcAi::SpeechSynthesis::Error, :speech_configuration_requires_review
    end

    previous.key?(key) ? input.merge(key => previous[key]) : input
  end

  def initialize(account:, member:, provider_id:)
    @account = account
    @member_id = member&.id
    @user_id = member&.user_id
    @provider_id = provider_id
  end

  def call(input:, expected_revision:)
    @account.with_lock do
      authorize!
      @provider = @account.jrc_ai_providers.lock.find(@provider_id)
      verify_revision!(expected_revision)
      configuration = normalize!(input)
      persist!(configuration)
      provider
    end
  end

  private

  def authorize!
    @member = @account.account_users.find_by!(id: @member_id, user_id: @user_id)
    allowed = @account.active? && @member.administrator? && @member.permissions.include?('administrator') &&
              @member.user.reload.active_for_authentication?
    raise Pundit::NotAuthorizedError unless allowed
  end

  def verify_revision!(value)
    valid = value.is_a?(String) && value.match?(/\A[0-9a-f]{64}\z/) &&
            ActiveSupport::SecurityUtils.secure_compare(value, self.class.revision(provider))
    raise JrcAi::SpeechSynthesis::Error, :speech_configuration_changed unless valid
  end

  def normalize!(input)
    validate_input!(input)
    if input.fetch('enabled') && !self.class.capabilities(provider)[:configuration_available]
      raise JrcAi::SpeechSynthesis::Error, :speech_adapter_unavailable
    end

    model = input.fetch('model')
    valid_model = JrcAi::SpeechSynthesis::Configuration::MODELS.key?(model)
    valid_model ||= !input.fetch('enabled') && model.nil?
    raise JrcAi::SpeechSynthesis::Error, :speech_configuration_invalid unless valid_model

    { 'enabled' => input.fetch('enabled'), 'adapter' => 'openai_speech_v1', 'model' => model }
  end

  def validate_input!(input)
    valid = input.is_a?(Hash) && input.keys.all?(String) && input.keys.sort == %w[enabled model] &&
            [true, false].include?(input['enabled'])
    raise JrcAi::SpeechSynthesis::Error, :speech_configuration_invalid unless valid
  end

  def persist!(configuration)
    previous = provider.settings['institutional_speech']
    return if previous == configuration

    provider.update!(settings: provider.settings.merge('institutional_speech' => configuration))
    Audited.audit_class.create!(
      auditable: provider, associated: @account, user: @member.user, action: 'update', comment: COMMENT,
      audited_changes: { 'institutional_speech' => [safe_snapshot(previous), configuration],
                         'account_id' => @account.id.to_s, 'provider_id' => provider.id.to_s, 'schema_version' => 1 }
    )
  end

  def safe_snapshot(value)
    return nil unless value.is_a?(Hash)

    { 'enabled' => [true, false].include?(value['enabled']) ? value['enabled'] : nil,
      'adapter' => value['adapter'] == 'openai_speech_v1' ? value['adapter'] : nil,
      'model' => JrcAi::SpeechSynthesis::Configuration::MODELS.key?(value['model']) ? value['model'] : nil }
  end
end
