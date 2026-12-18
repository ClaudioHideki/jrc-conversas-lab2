# frozen_string_literal: true

require 'rails_helper'

# Native records and current policies. The descriptor below is deliberately not
# a SQL success receipt: this resolver neither authorizes dispatch nor sends.
RSpec.describe JrcContactCenter::EndingActions::NativeNotificationRecipient do
  include_context 'with native ending rule configuration'

  let(:recipient_user) { create(:user, account: account, role: :agent) }
  let(:recipient) { account.account_users.find_by!(user: recipient_user) }
  let(:task) do
    JrcProjects::Tasks::Create.call(account_user: member, project: project,
                                    attributes: { title: 'SYNTHETIC recipient target', assignee_id: recipient_user.id })
  end
  let(:descriptor_class) { Struct.new(:account_id, :destination_kind, :operation, :target_type, :target_id, keyword_init: true) }
  let(:descriptor) do
    descriptor_class.new(account_id: account.id, destination_kind: 'project_task', operation: 'create_task',
                         target_type: 'JrcProjects::Task', target_id: task.id)
  end
  let(:command) { described_class.new(account: account, member: member) }
  let(:read_current) do
    lambda do
      command.call(execution: descriptor) { |owner, record, reference| [owner.id, record.id, reference] }
    end
  end

  before do
    recipient.update!(jrc_projects_enabled: true,
                      jrc_projects_permissions: { 'projects.project.view' => true, 'projects.task.view' => true })
    JrcProjects::ProjectMember.create!(account: account, project: project, user: recipient_user, role: 'viewer')
  end

  it 'resolves the actual assigned member rather than the creator or administrator' do
    result = read_current.call
    expect(result.first).to eq(recipient.id)
    expect(result.first).not_to eq(member.id)
    expect(result.last).to eq(kind: 'project_task', id: task.id.to_s, project_id: project.id.to_s)
    expect(recipient.role).to eq('agent')
    expect(recipient.reload.jrc_projects_permissions).to eq('projects.project.view' => true, 'projects.task.view' => true)
  end

  it 'does not send, enqueue or grant anything while resolving current ownership' do
    task
    expected = [Notification.count, JrcContactCenter::EndingDestinationAttempt.count, recipient.reload.attributes]
    read_current.call
    expect([Notification.count, JrcContactCenter::EndingDestinationAttempt.count, recipient.reload.attributes]).to eq(expected)
  end

  it 'rereads assignment on the next attempt rather than caching the first recipient' do
    expect(read_current.call.first).to eq(recipient.id)
    task.update!(assignee_id: actor.id)
    expect(read_current.call.first).to eq(member.id)
  end

  it 'does not fall back to the creator, an administrator or a team for an unassigned record' do
    task.update!(assignee_id: nil)
    expect { read_current.call }.to raise_error(JrcContactCenter::OperationError, 'ending_notification_recipient_unassigned')
    expect(Notification.where(account: account)).to be_empty
  end

  it 'rechecks current recipient task visibility after the resolver has been instantiated' do
    command
    task
    recipient.update!(jrc_projects_permissions: recipient.jrc_projects_permissions.merge('projects.task.view' => false))
    expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
    expect(Notification.where(account: account)).to be_empty
  end

  it 'does not infer recipient project visibility from its assignment or account membership' do
    task
    project.update!(visibility: 'private')
    project.project_members.find_by!(user_id: recipient_user.id).destroy!
    expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'rejects a currently unavailable recipient instead of using an older membership' do
    task
    recipient.update!(jrc_projects_enabled: false)
    expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'rechecks native recipient authentication eligibility' do
    task
    recipient_user.update!(confirmed_at: nil)
    expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'rechecks the current actor instead of retaining cached administrator access' do
    task
    command
    member.update!(role: :agent, jrc_projects_enabled: false)
    expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'rejects a foreign-account descriptor without resolving or exposing its target' do
    task
    descriptor.account_id = create(:account).id
    expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
    expect(Notification.where(account: account)).to be_empty
  end

  it 'rejects an unsupported native type rather than constantizing it' do
    task
    descriptor.target_type = 'User'
    expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'does not resolve targets while the account is inactive' do
    task
    account.update!(status: 'suspended')
    expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'requires a block so later delivery cannot use authority returned after locks have ended' do
    expect { command.call(execution: descriptor) }.to raise_error(ArgumentError, 'Native recipient block required')
  end

  it 'holds a real native transaction through the recipient block without modifying the target' do
    original = task.attributes
    command.call(execution: descriptor) do |owner, record, reference|
      expect(Account.connection.transaction_open?).to be(true)
      expect([owner.id, record.id, reference.fetch(:id)]).to eq([recipient.id, task.id, task.id.to_s])
    end
    expect(task.reload.attributes).to eq(original)
  end

  context 'with a native CRM Lead owner' do
    let(:lead) do
      account.jrc_crm_leads.create!(name: 'SYNTHETIC responsible lead', owner: recipient_user, business_unit_id: business.id)
    end
    let(:descriptor) do
      descriptor_class.new(account_id: account.id, destination_kind: 'crm', operation: 'create_lead',
                           target_type: 'JrcCrm::Lead', target_id: lead.id)
    end

    before do
      account.enable_features!('jrc_crm')
      member.update!(crm_enabled: true)
      recipient.update!(crm_enabled: true)
      JrcCrm::UserBusinessUnit.create!(account: account, user: recipient_user, scope: 'GROUP', active: true, structure_managed: true)
    end

    it 'resolves owner_id through the current native CRM ownership and organizational policies' do
      result = read_current.call
      expect(result.first).to eq(recipient.id)
      expect(result.last).to eq(kind: 'crm_lead', id: lead.id.to_s)
      expect(result.first).not_to eq(member.id)
      expect(Notification.where(account: account)).to be_empty
    end

    it 'does not retain CRM authority after the current recipient module access is withdrawn' do
      expect(read_current.call.first).to eq(recipient.id)
      restricted = create(:custom_role, account: account, permissions: [])
      recipient.update!(custom_role: restricted)
      expect(recipient.reload.permissions).not_to include('jrc_crm')
      expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
      expect(Notification.where(account: account)).to be_empty
    end

    it 'preserves native CRM read authority when only the legacy creation flag changes' do
      expect(read_current.call.first).to eq(recipient.id)
      recipient.update!(crm_enabled: false)
      expect(recipient.reload.permissions).to include('jrc_crm')
      expect(read_current.call.first).to eq(recipient.id)
      expect(Notification.where(account: account)).to be_empty
    end

    it 'uses a reassigned actual Lead owner rather than a recipient cached at construction' do
      expect(read_current.call.first).to eq(recipient.id)
      lead.update!(owner: actor)
      expect(read_current.call.first).to eq(member.id)
      expect(lead.reload.owner_id).to eq(actor.id)
      expect(Notification.where(account: account)).to be_empty
    end

    it 'refuses an owned Lead outside the current recipient CRM unit without granting organizational coverage' do
      lead
      other = JrcCrm::BusinessUnit.create!(account: account, operating_company: issuer,
                                           name: 'SYNTHETIC recipient other unit', code: 'NOTICE_OTHER', active: true)
      coverage = JrcCrm::UserBusinessUnit.where(account: account, user: recipient_user).sole
      coverage.update!(scope: 'BUSINESS_UNIT', company_id: issuer.id, business_unit_id: other.id)
      expect(lead.reload.owner_id).to eq(recipient_user.id)
      expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
      expect(coverage.reload.business_unit_id).to eq(other.id)
      expect(Notification.where(account: account)).to be_empty
    end

    context 'with a native CRM Activity responsible user' do
      let(:activity) do
        account.jrc_crm_activities.create!(title: 'SYNTHETIC responsible activity', activity_type: 'call', user: recipient_user,
                                           lead: lead, business_unit_id: business.id, status: 'completed',
                                           due_at: Time.current, completed_at: Time.current)
      end
      let(:descriptor) do
        descriptor_class.new(account_id: account.id, destination_kind: 'crm', operation: 'create_activity',
                             target_type: 'JrcCrm::Activity', target_id: activity.id)
      end

      it 'resolves user_id as the current native Activity responsible without borrowing the original actor' do
        result = read_current.call
        expect(result.first).to eq(recipient.id)
        expect(result.last).to eq(kind: 'crm_activity', id: activity.id.to_s)
        expect(result.first).not_to eq(member.id)
        expect(Notification.where(account: account)).to be_empty
      end

      it 'revalidates Activity ownership and module access before returning a later recipient' do
        expect(read_current.call.first).to eq(recipient.id)
        restricted = create(:custom_role, account: account, permissions: [])
        recipient.update!(custom_role: restricted)
        expect(recipient.reload.permissions).not_to include('jrc_crm')
        expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
        expect(Notification.where(account: account)).to be_empty
      end
    end
  end

  context 'with a native Service Desk assignee membership' do
    include_context 'JRC Service Desk domain'
    let(:sd_account) { account }
    let(:sd_user) { recipient_user }
    let(:sd_account_user) { recipient }
    let(:ticket) { sd_ticket(assignee_membership: sd_membership) }
    let(:recipient_corporate_coverage) do
      JrcCrm::UserBusinessUnit.create!(account: account, user: recipient_user, scope: 'BUSINESS_UNIT', company_id: issuer.id,
                                       business_unit_id: business.id, active: true, structure_managed: true)
    end
    let(:descriptor) do
      descriptor_class.new(account_id: account.id, destination_kind: 'service_desk', operation: 'create_ticket',
                           target_type: 'JrcServiceDesk::Ticket', target_id: ticket.id)
    end

    before do
      business.update!(settings: business.settings.merge('service_desk_unit_id' => sd_unit.id.to_s))
      recipient_corporate_coverage
    end

    it 'resolves the exact current-account assignee membership through the native Ticket policy' do
      result = read_current.call
      expect(result.first).to eq(recipient.id)
      expect(result.last).to eq(kind: 'service_desk_ticket', id: ticket.id.to_s)
      expect(ticket.reload.assignee_account_user.id).to eq(recipient.id)
      expect(Notification.where(account: account)).to be_empty
    end

    it 'does not treat a stored assignee as a grant after its current unit membership is inactive' do
      expect(read_current.call.first).to eq(recipient.id)
      sd_membership.update!(active: false)
      expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
      expect(Notification.where(account: account)).to be_empty
    end

    it 'does not replace withdrawn corporate unit coverage with the still-active operational assignment' do
      expect(read_current.call.first).to eq(recipient.id)
      recipient_corporate_coverage.update!(active: false)
      expect(sd_membership.reload.active).to be(true)
      expect { read_current.call }.to raise_error(Pundit::NotAuthorizedError)
      expect(Notification.where(account: account)).to be_empty
    end

    it 'does not replace an unassigned Ticket with a team, supervisor or administrator recipient' do
      ticket.update!(assignee_membership: nil)
      expect { read_current.call }.to raise_error(JrcContactCenter::OperationError) do |error|
        expect(error.code).to eq('ending_notification_recipient_unassigned')
      end
      expect(Notification.where(account: account)).to be_empty
      expect(ticket.reload.assignee_account_user).to be_nil
    end
  end
end
