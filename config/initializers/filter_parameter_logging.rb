# Be sure to restart your server when you modify this file.

# Configure sensitive parameters which will be filtered from the log file.
Rails.application.config.filter_parameters += [
  :password, :secret, :_key, :auth, :crypt, :salt, :certificate, :otp, :access, :private, :protected, :ssn,
  :otp_secret, :otp_code, :backup_code, :mfa_token, :otp_backup_codes, :identifier_hash,
  :message, :context, :history, :summary, :suggested_reply, :body, :audio, :audio_base64, :arguments, :objective,
  :source_ciphertext, :credential_ciphertext, :content, :workflow_json, :secrets, :payload_ciphertext, :flow_approvals
]

# Regex to filter all occurrences of 'token' in keys except for 'website_token'
filter_regex = /\A(?!.*\bwebsite_token\b).*token/i

# Apply the regex for filtering
Rails.application.config.filter_parameters += [filter_regex]
Rails.application.config.filter_parameters += [:encrypted_control_key, :control_key, :controlKey, :pairing_code, :qrcode, :qr_code]
Rails.application.config.filter_parameters += [:pabx_username, :api_username]

Rails.application.config.filter_parameters += [:csv, :signature_strokes, :document_photo]

# Backoffice documentary content and human review are never request-log payloads.
Rails.application.config.filter_parameters += [:file, :files, :reason, :justification, :description, :extracted_fields]
Rails.application.config.filter_parameters += [:next_step, :customer_feedback, :change_reason, :result, :notes]
Rails.application.config.filter_parameters += [:personal_tax_identifier, :cpf, :lookup_digest]
Rails.application.config.filter_parameters += [:column_mapping, :import_options]

# Configurable Backoffice answers may contain private signer/customer values.
Rails.application.config.filter_parameters += [:answer]

# Approval catalog imports contain proposed people and must never become request-log payloads.
Rails.application.config.filter_parameters += [:catalog_import]

# Local IVR payloads and DTMF are never request-log content.
Rails.application.config.filter_parameters += [:ivr_draft, :ivr_preview, :ivr_simulation]

# ACW library schemas may contain private labels and choices.
Rails.application.config.filter_parameters += [:acw_form]

# Deferred pause requests contain private operator justification and scope.
Rails.application.config.filter_parameters += [:deferred_pause_request, :expected_approval_digest]

# Private native qualification responses are never logged as request payloads.
Rails.application.config.filter_parameters += [:acw_form_answers]

# Institutional speech input and receipt keys never become request-log content.
Rails.application.config.filter_parameters += [:institutional_speech_parameters, :institutional_speech_key]
Rails.application.config.filter_parameters += [:envelope, :staged_bytes]

Rails.application.config.filter_parameters += [:brd_input, /\Aconfirmation\z/i, :pinCode, :identify, :two_factor_code, :nova_senha, :eai_key]
Rails.application.config.filter_parameters += [:operator_session]
