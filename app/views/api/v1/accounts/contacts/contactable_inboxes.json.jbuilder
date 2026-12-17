json.payload do
  json.array! @contactable_inboxes do |contactable_inbox|
    json.inbox do
      json.partial! 'api/v1/models/inbox_slim', formats: [:json], resource: contactable_inbox[:inbox]
      json.service_desk_reply_channel contactable_inbox[:service_desk_reply_channel] if contactable_inbox.key?(:service_desk_reply_channel)
    end
    json.source_id contactable_inbox[:source_id]
  end
end
