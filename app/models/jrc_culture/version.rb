# frozen_string_literal: true

class JrcCulture::Version < ApplicationRecord
  self.table_name = 'jrc_culture_versions'

  belongs_to :manual
  has_many :audiences, class_name: 'JrcCulture::Audience', dependent: :restrict_with_exception
  has_many :assets, class_name: 'JrcCulture::Asset', dependent: :restrict_with_exception
  has_many :participations, class_name: 'JrcCulture::Participation', dependent: :restrict_with_exception

  validates :title, presence: true, length: { maximum: 150 }
  validates :description, length: { maximum: 4_000 }
  validates :category, inclusion: { in: %w[manual procedure policy template] }
  validates :document_code, length: { maximum: 50 }
  validates :department, length: { maximum: 100 }
  validates :content, length: { maximum: 50_000 }
  validates :owner_name, length: { maximum: 120 }
  validates :tags, length: { maximum: 250 }
  validates :evidence_mode, inclusion: { in: %w[signature photo both] }
  validates :reading_days, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 365 }, allow_nil: true
  validates :state, inclusion: { in: %w[draft published inactive withdrawn] }
  attr_readonly :manual_id, :number, :title, :description, :category, :document_code, :department, :review_on, :content, :owner_name, :tags, :reading_days, :evidence_mode

  scope :published, -> { where(state: 'published') }
end
