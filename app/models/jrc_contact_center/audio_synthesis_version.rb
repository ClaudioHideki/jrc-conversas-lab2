# frozen_string_literal: true

# One exact synthesis source survives direct saves and subsequent native copies.
class JrcContactCenter::AudioSynthesisVersion < JrcContactCenter::ApplicationRecord
  include JrcApprovals::Immutable
  include JrcContactCenter::AdministrativeAuditable

  belongs_to :audio_synthesis_request, class_name: 'JrcContactCenter::AudioSynthesisRequest'
  belongs_to :audio_version, class_name: 'JrcContactCenter::AudioVersion'
  belongs_to :copied_from_version, class_name: 'JrcContactCenter::AudioVersion', optional: true
end
