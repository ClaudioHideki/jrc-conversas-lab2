# frozen_string_literal: true

# Presentation only. Do not alter the encrypted source, revision or publication plan.
module JrcContactCenter::PabxNumberDisplay
  DIRECTORIES = { 'T' => 'times', 'P' => 'custom_groups' }.freeze

  def self.label(did, fallback)
    return fallback unless did.is_a?(String) && did.match?(/\A\+?[0-9]{5,20}\z/)
    return fallback unless fallback == "•••• #{did.last(4)}"

    did
  end

  def self.fields(row, directories)
    { name: label(row[:did], row[:name]), route_name: route_name(row, directories) }.compact
  end

  # A bare via or forward_alias cannot identify the schedule. Only match a
  # verified destination in the corresponding directory of this same review.
  def self.route_name(row, directories)
    return unless directories && confirmed?(row)

    directory = directories[DIRECTORIES[row[:route_code]]]
    return unless directory && directory[:state] == 'ok'

    directory[:items].find { |item| item[:id] == row[:route_ref] }&.fetch(:name)
  end

  def self.confirmed?(row)
    !row[:unconfirmed] && row[:route_ref].present? && (row[:via].blank? || row[:via] == row[:route_code])
  end
end
