module Api
  module V1
    module Accounts
      module JrcAi
        class ProvidersController < BaseController
          before_action :ensure_native_ai_administrator!
          before_action :set_provider, only: %i[show update destroy validate_configuration make_default speech_configuration]

          rescue_from ::JrcAi::SpeechSynthesis::Error, with: :render_speech_error

          def index
            render json: Current.account.jrc_ai_providers.preferred_first.map { |provider| serialize(provider) }
          end

          def show
            render json: serialize(@provider)
          end

          def create
            provider_write do
              provider = Current.account.jrc_ai_providers.new(provider_params)
              provider.settings = { 'usage_policy' => 'provider' }.merge(provider.settings)
              provider.created_by = Current.user
              if provider.save
                render json: serialize(provider), status: :created
              else
                render json: { errors: provider.errors.full_messages }, status: :unprocessable_entity
              end
            end
          end

          def update
            provider_write do
              if @provider.update(provider_update_attributes)
                render json: serialize(@provider)
              else
                render json: { errors: @provider.errors.full_messages }, status: :unprocessable_entity
              end
            end
          end

          def destroy
            provider_write do
              @provider.destroy!
              head :no_content
            end
          end

          def validate_configuration
            provider_write do
              error = validation_error(@provider) || confirmed_models_error
              ensure_native_ai_administrator!
              if error.present?
                @provider.update!(status: 'error', last_error: error, last_validated_at: Time.current)
                render json: serialize(@provider).merge(message: error), status: :unprocessable_entity
                next
              end

              @provider.update!(status: 'configured', last_error: nil, last_validated_at: Time.current)
              render json: serialize(@provider).merge(
                message: 'Chave e modelos confirmados pela API. A geração será verificada na próxima chamada do NICO.',
                live_test_performed: true, inference_performed: false
              )
            end
          end

          def make_default
            provider_write do
              @provider.update!(default_provider: true, active: true)
              render json: serialize(@provider)
            end
          end

          def speech_configuration
            response.headers['Cache-Control'] = 'no-store'
            command = ::JrcAi::SpeechSynthesis::ProviderSettings.new(
              account: Current.account, member: Current.account_user, provider_id: @provider.id
            )
            @provider = command.call(input: speech_input, expected_revision: params[:expected_revision])
            render json: serialize(@provider)
          end

          def model_catalogue
            provider = catalogue_provider
            catalogue = ::JrcAi::ModelCatalogue.fetch(provider)
            ensure_native_ai_administrator!
            render json: catalogue
          rescue ::JrcAi::ModelCatalogue::Error => e
            render json: { message: e.message }, status: :unprocessable_entity
          end

          private

          def confirmed_models_error
            catalogue = ::JrcAi::ModelCatalogue.fetch(@provider)
            ids = catalogue[:models].pluck(:id)
            return if [@provider.default_model, @provider.fast_model, @provider.advanced_model].compact.all? { |id| ids.include?(id) }

            'Selecione modelos disponíveis no catálogo deste provedor.'
          rescue ::JrcAi::ModelCatalogue::Error => e
            e.message
          end

          def catalogue_provider
            provider = params[:id].present? ? Current.account.jrc_ai_providers.find(params[:id]) : Current.account.jrc_ai_providers.new
            attributes = provider_params(provider).to_h
            validate_catalogue_provider_change!(provider, attributes)
            attributes.delete('api_key') if attributes['api_key'].blank?
            provider.assign_attributes(attributes)
            provider
          end

          def validate_catalogue_provider_change!(provider, attributes)
            changed = provider.persisted? && attributes.key?('provider_type') && provider.provider_type != attributes['provider_type']
            raise ::JrcAi::ModelCatalogue::Error, 'Informe a chave do novo provedor.' if changed && attributes['api_key'].blank?
          end

          def ensure_native_ai_administrator!
            Current.account_user&.reload
            ensure_ai_administrator!
            valid = Current.account.active? && Current.user.reload.active_for_authentication? &&
                    Current.account_user.permissions.include?('administrator')
            raise Pundit::NotAuthorizedError unless valid
          end

          def provider_write
            Current.account.with_lock do
              ensure_native_ai_administrator!
              @provider&.lock!
              raise ActiveRecord::RecordNotFound if @provider && @provider.account_id != Current.account.id

              yield
            end
          end

          def render_speech_error(error)
            status = error.code == :speech_configuration_changed ? :conflict : :unprocessable_entity
            render json: { error: error.code }, status: status
          end

          def provider_update_attributes
            attributes = provider_params.to_h
            if attributes['api_key'].blank? && attributes[:api_key].blank?
              attributes.delete('api_key')
              attributes.delete(:api_key)
            end
            attributes
          end

          def speech_input
            input = params.require(:speech)
            valid = input.is_a?(ActionController::Parameters) && input.keys.sort == %w[enabled model]
            raise ::JrcAi::SpeechSynthesis::Error, :speech_configuration_invalid unless valid

            input.permit(:enabled, :model).to_h
          end

          def set_provider
            @provider = Current.account.jrc_ai_providers.find(params[:id])
          end

          def provider_params(existing_provider = @provider)
            permitted = params.require(:provider).permit(
              :provider_type, :name, :api_key, :base_url, :default_model,
              :fast_model, :advanced_model, :monthly_token_limit,
              :monthly_budget_cents, :active, :default_provider, settings: {}
            )
            return permitted unless permitted.key?(:settings)

            settings = (existing_provider&.settings || {}).merge(permitted[:settings].to_h.except('provider_observation'))
            permitted[:settings] = ::JrcAi::SpeechSynthesis::ProviderSettings.general_settings(existing_provider, settings)
            permitted
          end

          def validation_error(provider)
            return 'Informe uma API Key.' unless provider.api_key_configured?
            return 'Informe o modelo padrao.' if provider.default_model.blank?
            return 'Informe a URL base para este provedor.' if provider.base_url.blank? && provider.provider_type != 'openai'

            nil
          end

          def serialize(provider)
            fields = %w[id provider_type name base_url default_model fast_model advanced_model monthly_token_limit
                        monthly_budget_cents active default_provider status last_validated_at last_error settings created_at updated_at]
            provider.slice(*fields).symbolize_keys.merge(
              api_key_configured: provider.api_key_configured?, masked_api_key: provider.masked_api_key,
              openai_compatible: provider.openai_compatible?,
              runtime_supported: provider.runtime_supported?,
              settings: provider.settings.except('provider_observation'),
              provider_observation: provider.settings['provider_observation'],
              speech_capabilities: ::JrcAi::SpeechSynthesis::ProviderSettings.capabilities(provider)
            )
          end
        end
      end
    end
  end
end
