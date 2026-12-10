json.id resource.id
# could be nil for a deleted agent hence the safe operator before account id
json.account_id Current.account&.id
json.availability_status resource.availability_status
json.availability resource.current_account_user&.availability
json.auto_assignment_enabled resource.current_account_user&.auto_assignment_enabled?
json.auto_offline resource.auto_offline
json.confirmed resource.confirmed?
json.email resource.email
json.provider resource.provider
json.available_name resource.available_name
json.custom_attributes resource.custom_attributes if resource.custom_attributes.present?
json.name resource.name
json.role resource.role
json.thumbnail resource.avatar_url
json.custom_role_id resource.current_account_user&.custom_role_id if ChatwootApp.enterprise?

json.backoffice_operational_access resource.current_account_user&.backoffice_operational_access? if Current.account_user&.administrator?
json.crm_enabled resource.current_account_user&.administrator? || resource.current_account_user&.crm_enabled?
