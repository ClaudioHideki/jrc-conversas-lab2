# frozen_string_literal: true

# A missing ID alone is insufficient when another entry can represent the same destination.
module Pabx::BrdRemovalChecks
  private

  def catalog_removal?
    %w[numbers ivr].include?(@resource)
  end

  def confirmed_removal(expected_id)
    return unless expected_id == @plan.fetch('external_id')

    present = catalog_removal? ? catalog_record_present?(expected_id) : extension_present?(expected_id)
    { id: expected_id } unless present
  end

  def extension_present?(expected_id)
    rows('extensions').any? do |id, (item, raw)|
      id == expected_id || item[:name] == @plan['source']['name'] || raw['name'].to_s == @plan['sip_number']
    end
  end

  def extension_removal
    item, raw = find!('extensions', @plan.fetch('external_id'))
    number = @plan.fetch('source').fetch('name')
    sip = @plan.fetch('sip_number')
    changed! unless item[:name] == number
    ambiguous = rows('extensions').any? do |id, (other, data)|
      id != item[:id] && (other[:name] == number || data['name'].to_s == sip)
    end
    changed! if ambiguous
    JrcContactCenter::ConfigurationRevision.content_token([item, raw])
  end

  def catalog_record_present?(expected_id)
    rows(@resource).any? do |id, (item, raw)|
      next true if id == expected_id.to_s
      next item[:name] == @plan['source']['name'] if @resource == 'ivr'

      projection(item, raw)[:did] == @plan.fetch('number')
    end
  end

  def catalog_removal
    item, raw = find!(@resource, @plan.fetch('external_id'))
    verify!(raw)
    row = projection(item, raw)
    changed! if row[:deletable] == false || row[:name] != @plan['source']['name']
    if @resource == 'numbers'
      changed! unless row[:did] == @plan.fetch('number')
    else
      compare_menu!(row)
    end
    JrcContactCenter::ConfigurationRevision.content_token([row, raw])
  end
end
