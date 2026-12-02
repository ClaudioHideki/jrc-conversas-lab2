module Api
  module V1
    module Accounts
      module Crm
        class SettingsController < BaseController
          before_action :ensure_crm_admin!, only: :update_lead_fields

          def lead_fields
            render json: { fields: Array(crm_scope.custom_attributes['lead_additional_fields']) }
          end

          def update_lead_fields
            fields = params[:fields]
            unless fields.is_a?(Array) && fields.size <= 30 && fields.all? { |field| field.is_a?(String) && field.strip.length.between?(1, 80) }
              return head :unprocessable_entity
            end

            names = fields.map(&:strip)
            return head :unprocessable_entity unless names.map(&:downcase).uniq.size == names.size

            crm_scope.with_lock do
              crm_scope.update!(custom_attributes: crm_scope.custom_attributes.merge('lead_additional_fields' => names))
            end
            render json: { fields: names }
          end

          def show
            settings = {
              default_pipeline_id: crm_scope.custom_attributes['default_pipeline_id'],
              require_lost_reason: crm_scope.custom_attributes['require_lost_reason'] || false
            }
            render json: settings
          end

          def update
            updated_attributes = crm_scope.custom_attributes.merge(settings_params)
            
            if crm_scope.update(custom_attributes: updated_attributes)
              render json: { message: 'Settings updated successfully' }
            else
              render json: { errors: crm_scope.errors.full_messages }, status: :unprocessable_entity
            end
          end

          private

          def settings_params
            params.require(:settings).permit(:default_pipeline_id, :require_lost_reason).to_h
          end
        end
      end
    end
  end
end
