# frozen_string_literal: true

namespace :service_desk do
  desc 'Diagnose, confirm or revoke a ticket reply identity (dry-run by default)'
  task reply_identity: :environment do
    account = Account.find(JrcServiceDesk::Input.id(ENV.fetch('ACCOUNT_ID')))
    actor_id = JrcServiceDesk::Input.id(ENV.fetch('ACTOR_ID'))
    member = account.account_users.find_by!(user_id: actor_id)
    service = JrcServiceDesk::ReplyIdentityService.new(user_context: { account: account, user: member.user, account_user: member })
    scope = { ticket_id: JrcServiceDesk::Input.id(ENV.fetch('TICKET_ID')), inbox_id: JrcServiceDesk::Input.id(ENV.fetch('INBOX_ID')) }
    operation = ENV.fetch('OPERATION', 'diagnose')
    dry_run = ENV.fetch('APPLY', '0') != '1'
    before = service.review(**scope)
    puts JSON.pretty_generate(operation: operation, dry_run: dry_run, before: before)

    result = case operation
             when 'diagnose' then nil
             when 'confirm'
               service.confirm(**scope, recipient_id: ENV.fetch('RECIPIENT_ID'), conversation_id: ENV['CONVERSATION_ID'].presence,
                               reason: ENV.fetch('REASON'), origin: 'server', dry_run: dry_run)
             when 'revoke'
               service.revoke(**scope, identity_id: ENV.fetch('IDENTITY_ID'), reason: ENV.fetch('REASON'), dry_run: dry_run)
             else
               raise ArgumentError, 'Unsupported operation. Use diagnose, confirm or revoke.'
             end
    puts JSON.pretty_generate(result: result, after: service.review(**scope)) if result
  end
end
