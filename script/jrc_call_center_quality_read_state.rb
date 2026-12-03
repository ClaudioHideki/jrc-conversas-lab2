# frozen_string_literal: true

require Rails.root.join('spec/integration/jrc_contact_center/owned_quality_source')

raise 'Exact owned source state arguments required' unless ARGV.length == 3

puts JSON.generate(SyntheticRecordedCallQualityReadState.change(Integer(ARGV[0]), Integer(ARGV[1]), ARGV[2]))
