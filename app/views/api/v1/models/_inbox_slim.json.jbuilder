json.id resource.id
json.avatar_url resource.try(:avatar_url)
json.channel_id resource.channel_id
json.name resource.name
json.channel_type resource.channel_type
json.jrc_broker_bound resource.jrc_broker_bound? if resource.api?
json.provider resource.channel.try(:provider)
