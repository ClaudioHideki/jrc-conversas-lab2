# frozen_string_literal: true

# Uses the existing native analysis/listening right, never human-review rights
# or an administrator fallback. No provider IO is performed by this capability.
class JrcContactCenter::EndingActions::ConfiguredNicoAction
  def initialize(account:, member:)
    @account = account
    @member = JrcOperations::Access.refresh(member)
  end

  def call(value, active:)
    normalized = JrcContactCenter::EndingActions::NicoDefinition.new.call(value)
    raise Pundit::NotAuthorizedError unless reference_available?
    raise JrcContactCenter::OperationError, 'ending_nico_configuration_unavailable' if active && !available?

    normalized
  end

  def reference_available?
    context = { account: @account, account_user: @member, user: @member.user.reload }
    @member.account_id == @account.id && @member.user.active_for_authentication? &&
      JrcContactCenter::ModulePolicy.new(context, :contact_center).recordings_listen?
  end

  def available?
    JrcVoiceQuality::OpenaiClient.new(account: @account).configured? && JrcVoiceQuality::SupabaseClient.new.configured?
  end
end
