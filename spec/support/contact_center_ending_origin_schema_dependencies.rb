# Test-only DDL dependency handling. Call exclusively inside the existing
# rollbackable migration examples; production foreign keys are never removed.
module ContactCenterEndingOriginSchemaDependencies
  # Only this rollbackable historical-installation fixture may detach the
  # known immediate account FKs, including prospective notification history.
  # Keep typed tables/data, all production
  # migrations and SQL untouched; never use CASCADE or disable constraints.
  def detach_typed_ending_scope_references(connection)
    raise 'Rollbackable test DDL required' unless Rails.env.test? && connection.transaction_open?

    tables = %i[jrc_contact_center_ending_destination_attempts jrc_contact_center_ending_destination_consents
                jrc_contact_center_ending_destination_executions jrc_contact_center_ending_destination_outcomes]
    present = tables.select { |table| connection.table_exists?(table) }
    raise 'Incomplete typed fixture dependency set' unless present.empty? || present == tables

    present.each { |table| connection.remove_foreign_key(table, :jrc_contact_center_ending_scope_accounts) }
    detach_notification_scope_reference(connection)
    detach_nico_scope_references(connection)
  end

  def detach_nico_scope_references(connection)
    tables = %i[jrc_contact_center_ending_nico_invocations jrc_contact_center_ending_nico_receipts]
    present = tables.select { |table| connection.table_exists?(table) }
    raise 'Incomplete Nico fixture dependency set' unless present.empty? || present == tables

    present.each { |table| connection.remove_foreign_key(table, :jrc_contact_center_ending_scope_accounts) }
  end

  def detach_notification_scope_reference(connection)
    notifications = :jrc_contact_center_ending_notification_deliveries
    return unless connection.table_exists?(notifications)

    connection.remove_foreign_key(notifications, :jrc_contact_center_ending_scope_accounts)
  end

  def detach_ending_origin_version_reference
    connection = ApplicationRecord.connection
    connection.execute('SET CONSTRAINTS cc_ending_readiness_version_fk IMMEDIATE')
    connection.remove_foreign_key(:jrc_contact_center_ending_action_readinesses, name: 'cc_ending_readiness_version_fk')
    ApplicationRecord.connection.remove_foreign_key(:jrc_contact_center_ending_action_origins,
                                                    name: 'cc_ending_execution_origin_version_fk')
  end

  def detach_ending_origin_scope_references
    connection = ApplicationRecord.connection
    detach_typed_ending_scope_references(connection)
    # Validate this owned deferred FK before fixture-only DDL. Never disable it
    # or alter the runtime deferrability; the enclosing test rolls back the DDL.
    connection.execute('SET CONSTRAINTS cc_ending_execution_leg_scope_fk IMMEDIATE')
    connection.remove_foreign_key(:jrc_contact_center_call_legs, name: 'cc_ending_execution_leg_scope_fk')
    connection.remove_foreign_key(:jrc_contact_center_ending_action_origins, name: 'cc_ending_execution_origin_scope_fk')
    %i[jrc_contact_center_ending_action_origins jrc_contact_center_ending_action_completions].each do |table|
      connection.remove_foreign_key(table, :jrc_contact_center_ending_scope_accounts)
    end
    connection.remove_foreign_key(:jrc_contact_center_ending_action_readinesses, :jrc_contact_center_ending_scope_accounts)
    connection.remove_foreign_key(:jrc_contact_center_ending_action_executions, :jrc_contact_center_ending_scope_accounts)
    connection.remove_foreign_key(:jrc_contact_center_ending_action_attempts, :jrc_contact_center_ending_scope_accounts)
    connection.remove_foreign_key(:jrc_contact_center_ending_action_attempt_outcomes, :jrc_contact_center_ending_scope_accounts)
  end
end
