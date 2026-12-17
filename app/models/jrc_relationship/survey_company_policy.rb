class JrcRelationship::SurveyCompanyPolicy < ApplicationRecord
  self.table_name = 'jrc_relationship_survey_company_policies'
  belongs_to :account
  belongs_to :company, class_name: 'JrcCustomers::Company'
  belongs_to :approved_by, class_name: 'User'
  validates :approval_reference, presence: true, if: :transactional?
  validates :approval_reference, length: { maximum: 240 }
  validate :company_scope

  private

  def company_scope
    errors.add(:company, 'wrong account') unless company&.account_id == account_id
  end
end
