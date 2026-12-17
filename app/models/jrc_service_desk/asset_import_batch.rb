# frozen_string_literal: true

class JrcServiceDesk::AssetImportBatch < JrcServiceDesk::UnitRecord
  has_many :operational_resources, class_name: 'JrcServiceDesk::OperationalResource', dependent: :restrict_with_error

  validates :filename, presence: true, length: { maximum: 255 }
  validates :digest, format: { with: /\A[a-f0-9]{64}\z/ }
end
