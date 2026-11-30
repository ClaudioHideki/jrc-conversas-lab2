require 'rails_helper'

RSpec.describe JrcContactCenter::ModulePolicy, '#recordings_share?' do
  let(:account) { create(:account) }
  let(:user) { create(:user, :contact_center_eligible, account: account, role: :agent) }
  let(:member) { account.account_users.find_by!(user: user) }
  let(:grant) { JrcContactCenter::AccessGrant.find_by!(account_user: member) }
  let(:share) { 'jrc_contact_center_recordings_share' }
  let(:view) { %w[jrc_contact_center_view jrc_contact_center_recordings_view] }
  let(:role) { create(:custom_role, account: account, permissions: view) }
  let(:team) { create(:team, account: account) }
  let(:policy) { described_class.new({ account: account.reload, account_user: member.reload, user: user }, :contact_center) }

  before do
    account.enable_features!('jrc_contact_center')
    member.update!(custom_role: role)
  end

  it 'does not infer sharing from any existing right or native administrator status' do
    role.update!(permissions: described_class::PERMISSIONS - [share])
    expect(policy.recordings_share?).to be(false)
    member.update!(role: :administrator, custom_role: nil)
    expect(policy.recordings_share?).to be(false)
  end

  it 'requires an explicit grant and view access without conferring playback or download' do
    role.update!(permissions: view + [share])
    expect(policy.recordings_share?).to be(true)
    expect(policy.effective_permissions).to include(share)
    expect(policy.recordings_listen?).to be(false)
    expect(policy.recordings_download?).to be(false)
  end

  it 'honors individual denials over the profile and an explicit team source' do
    role.update!(permissions: view + [share])
    team.add_members([user.id])
    JrcContactCenter::AccessGrant.create!(account: account, team: team, allowed: [share])
    grant.update!(denied: [share])
    expect(policy.recordings_share?).to be(false)
    expect(policy.effective_permissions).not_to include(share)
  end

  it 'inherits an explicit active team source without activating an ineligible member' do
    team.add_members([user.id])
    JrcContactCenter::AccessGrant.create!(account: account, team: team, allowed: [share])
    expect(policy.recordings_share?).to be(true)
    grant.update!(eligible: false)
    expect(described_class.new({ account: account, account_user: member, user: user }, :contact_center).recordings_share?).to be(false)
  end

  it 'cannot grant the new right above the current operator authority' do
    member.update!(role: :administrator, custom_role: nil)
    grant.update!(allowed: view)
    expect { JrcContactCenter::GrantGuard.check!(actor: user, account: account, proposed: [share]) }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'requires independent view access even when the profile explicitly contains share' do
    role.update!(permissions: [share, 'jrc_contact_center_view'])
    expect(policy.recordings_share?).to be(false)
  end
end
