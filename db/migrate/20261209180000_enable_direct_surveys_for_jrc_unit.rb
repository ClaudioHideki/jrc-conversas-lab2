# frozen_string_literal: true

class EnableDirectSurveysForJrcUnit < ActiveRecord::Migration[7.1]
  class SurveyRule < ActiveRecord::Base
    self.table_name = 'jrc_relationship_survey_rules'
  end

  def up
    unit = JrcServiceDesk::Unit.find_by(id: 1, account_id: 1, name: 'JRC', active: true)
    return unless unit

    rule = SurveyRule.find_by(account_id: unit.account_id, automatic_unit_id: unit.id, active: true)
    return unless rule

    settings = rule.settings.deep_dup
    config = settings.fetch('automatic_service_desk')
    routes = config.fetch('inboxes')
    inboxes = Inbox.where(account_id: unit.account_id).includes(:channel).group_by do |inbox|
      JrcServiceDesk::NotificationEngine.channel(inbox)
    end
    %w[whatsapp email].each do |channel|
      candidates = inboxes.fetch(channel, [])
      routes[channel] ||= candidates.first.id if candidates.one?
    end
    config.merge!('channel' => 'auto', 'require_contact_consent' => false)
    return if settings == rule.settings

    rule.update!(settings: settings, version: rule.version + 1)
  end

  def down
    raise ActiveRecord::IrreversibleMigration, 'The original delivery preferences may have changed'
  end
end
