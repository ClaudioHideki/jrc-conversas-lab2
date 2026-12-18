class JrcApprovals::Eligibility
  def initialize(account:, company_id:, unit_id:, catalog_key: nil, source: nil)
    @account = account
    @company_id = company_id
    @unit_id = unit_id
    @catalog_key = catalog_key
    @resource_id = source.is_a?(Hash) ? source['resource_id'] : source&.resource_id
  end

  def candidates(step)
    ids = step.fetch('assignees').flat_map do |rule|
      case rule.fetch('type')
      when 'account_user' then [@account.account_users.find(rule.fetch('id')).id]
      when 'team'
        team = Team.where(account_id: @account.id).find(rule.fetch('id'))
        covered = JrcCrm::TeamScope.active.where(account_id: @account.id, team_id: team.id)
                                   .any? { |scope| scope.covers?(company_id: @company_id, business_unit_id: @unit_id) }
        raise JrcApprovals::Error, 'TEAM_SCOPE_NOT_AUTHORIZED' unless covered

        @account.account_users.where(user_id: team.members.select(:id)).pluck(:id)
      when 'custom_role'
        role = CustomRole.where(account_id: @account.id).find(rule.fetch('id'))
        @account.account_users.where(custom_role_id: role.id).pluck(:id)
      end
    end.uniq
    @account.account_users.includes(:user).where(id: ids).filter_map do |member|
      member.id if capable?(member)
    end.sort
  end

  def capable?(member)
    return false unless commercial_capable?(member)

    JrcApprovals::Authorization.new(account: @account, user: member.user)
                               .authorize!('decide', company_id: @company_id, unit_id: @unit_id)
    true
  rescue Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound
    false
  end

  def commercial_capable?(member)
    keys = JrcApprovals::CommercialCatalog::EVENTS.keys + JrcApprovals::FinancialCatalog::EVENTS.keys + [
      JrcApprovals::CommercialCatalog::PRICE_FAMILY, JrcApprovals::DraftReviewCatalog::KEY
    ] +
           JrcApprovals::GratuityCatalog::EVENTS.keys + [JrcApprovals::GratuityCatalog::FAMILY, JrcBackoffice::AuthorityCatalog::KEY]
    return true unless keys.include?(@catalog_key)

    @account.feature_enabled?('jrc_crm') && member.permissions.include?('jrc_crm')
  end
  private :commercial_capable?

  def plan!(definition, requester_id: nil)
    definition.fetch('steps').map do |step|
      ids = candidates(step)
      ids -= [requester_id] unless definition.fetch('allow_self_approval')
      quorum = step['mode'] == 'all' ? ids.size : step['quorum']
      # 'all' explicitly declares both its intended roster size and unanimity; disappearing members cannot lower it.
      raise JrcApprovals::Error, 'INSUFFICIENT_APPROVERS' if ids.empty? || quorum > ids.size ||
                                                             (step['mode'] == 'all' && step['quorum'] != ids.size)

      { 'code' => step['code'], 'principal_ids' => ids, 'quorum' => quorum }
    end
  end
end
