# frozen_string_literal: true

# Current Cadastro Mestre company through the explicit call/contact link.
# Neither the operating issuer nor matching phone numbers establish membership.
class JrcContactCenter::RecordingCompanyFilter
  def initialize(account:, member:, calls:)
    @account = account
    @member = member
    @calls = calls
  end

  def call(relation, id)
    directory = JrcCustomers::ContactDirectory.new(account: @account, actor: @member.user)
    contacts = directory.scope
    coverage = JrcCrm::CorporateCoverage.new(account: @account, user: @member.user)
    company = coverage.companies(@account.master_companies).find(id)
    matching = @calls.where(contact_id: contacts.where(company_id: company.id).select(:id))
    relation.where(external_unique_id: matching.select(:external_session_id))
  end
end
