# frozen_string_literal: true

# Project the existing Cadastro Mestre directory; operating issuers never become customer criteria.
class JrcContactCenter::RecordingPolicyCompanies
  def self.available?(context)
    JrcCustomers::DirectoryPolicy.new(context, :directory).access?
  end

  def self.validate_references!(account, ids)
    account.master_companies.where.not(relationship_type: 'internal').find(ids)
    true
  end

  def initialize(context:)
    @context = context
    @account = context.fetch(:account)
  end

  def scope
    JrcCustomers::ContactDirectory.new(account: @account, actor: @context.fetch(:user)).authorize!
    base = @account.master_companies.where.not(relationship_type: 'internal')
    JrcCrm::CorporateCoverage.new(account: @account, user: @context.fetch(:user)).companies(base)
  end

  def find(id)
    scope.find(JrcServiceDesk::Input.id(id))
  end

  def records(ids)
    return [] if ids.empty?

    scope.order(:id).find(ids)
  end

  def search(query)
    directory = JrcCustomers::DirectoryQuery.new(account: @account, filters: { q: query }).call
    scope.where(id: directory.reselect(:id)).order(:name, :id)
  end
end
