# frozen_string_literal: true

class Pabx::BrdExtensionPages < Pabx::BrdPages
  FIELDS = %w[id accountcode name alias alias_name ddd tronco identify gravacao sigame bloqfixo bloqcel bloqinterno
              bloqintl updated_at ativo register tiporamal web call_limit].freeze

  private

  def envelope(data)
    return data if data.is_a?(Array)

    invalid! unless data.is_a?(Hash)
    @verify.call(data) if data.key?('accountcode')
    reject_errors!(data)
    page = data['ramais']
    status = data['status']
    if page.is_a?(Hash) && status.is_a?(Hash)
      # Per-extension state is not a global success flag.
      reject_errors!(status)
    else
      verify_status!(data)
    end
    page
  end

  def project(row)
    invalid! unless row.is_a?(Hash)
    fields = row.slice(*FIELDS, *Pabx::BrdExtensionGuard::OPTIONAL.keys, *Pabx::BrdExtensionGuard::DESTINATIONS.values, 'segsqdo')
    # The catalog checks the type and scope of accountcode before using each row.
    invalid! if fields.except('accountcode').values.any? { |value| value.is_a?(Hash) || value.is_a?(Array) }
    conditions = row['fw_qdo']
    fields['fw_qdo'] = conditions if conditions.is_a?(Array) && (conditions - %w[O D N]).empty?
    fields
  end
end
