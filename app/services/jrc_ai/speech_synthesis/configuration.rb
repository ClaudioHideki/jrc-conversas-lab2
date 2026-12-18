# frozen_string_literal: true

require 'digest'
require 'uri'

# No provider fallback, implicit model, activation or credentials in the descriptor.
class JrcAi::SpeechSynthesis::Configuration
  LEGACY_SHUTDOWN_ON = Date.new(2027, 1, 6).freeze
  LEGACY_VOICES = %w[alloy ash coral echo fable onyx nova sage shimmer].freeze
  EXPRESSIVE_VOICES = (LEGACY_VOICES + %w[ballad verse marin cedar]).freeze
  MODELS = { 'tts-1' => false, 'tts-1-hd' => false, 'gpt-4o-mini-tts' => true }.freeze
  attr_reader :provider, :model

  def initialize(account:)
    @account = account
  end

  def call
    @account.reload
    unavailable!(:speech_account_inactive) unless @account.active?
    @provider = JrcAi::AccountProvider.resolve(@account)
    unavailable!(:speech_scope_unverified) unless provider.account_id == @account.id
    validate_settings!
    validate_adapter!
    self
  rescue JrcNico::RuntimeClient::Error
    unavailable!(:speech_provider_unavailable)
  end

  def voices
    instructions? ? EXPRESSIVE_VOICES : LEGACY_VOICES
  end

  def instructions?
    MODELS.fetch(model)
  end

  def descriptor
    { provider_id: provider.id.to_s, model: model, adapter: 'openai_speech_v1', voices: voices,
      maximum_characters: 4096, speed_minimum: 0.25, speed_maximum: 4.0, instructions_supported: instructions?,
      response_format: 'wav', supported_until: (LEGACY_SHUTDOWN_ON - 1).iso8601,
      external_capability_homologated: false }
  end

  def fingerprint
    # Internal comparison only. Neither the key nor this digest is a browser capability or audit payload.
    credential_digest = Digest::SHA256.hexdigest(provider.api_key)
    binding = [@account.id, provider.id, provider.request_base_url, model, credential_digest]
    Digest::SHA256.hexdigest(JSON.generate(binding))
  end

  private

  def validate_settings!
    settings = provider.settings['institutional_speech']
    unavailable!(:speech_not_enabled) unless settings.is_a?(Hash) && settings['enabled'] == true
    valid = settings.keys.sort == %w[adapter enabled model] && settings['adapter'] == 'openai_speech_v1'
    unavailable!(:speech_configuration_invalid) unless valid && MODELS.key?(settings['model'])

    @model = settings.fetch('model')
  end

  def validate_adapter!
    url = URI.parse(provider.request_base_url)
    valid = provider.provider_type == 'openai' && url.to_s == 'https://api.openai.com/v1'
    unavailable!(:speech_adapter_unavailable) unless valid
    unavailable!(:speech_adapter_retired) if Time.zone.today >= LEGACY_SHUTDOWN_ON
  rescue URI::InvalidURIError
    unavailable!(:speech_configuration_invalid)
  end

  def unavailable!(code)
    raise JrcAi::SpeechSynthesis::Error, code
  end
end
