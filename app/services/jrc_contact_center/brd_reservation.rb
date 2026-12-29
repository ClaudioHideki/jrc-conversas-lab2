# frozen_string_literal: true

module JrcContactCenter::BrdReservation
  private

  def request_target
    identity = @command.values.slice(*@operation.identifiers, 'id')
    Digest::SHA256.hexdigest([@operation.spec['area'], identity].to_json)
  end

  def reserve_request(confirmation, before)
    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      current!(lock: true)
      verify_targets!
      JrcContactCenter::BrdRemovalGuard.new(@account, @origin).check!(@operation.id, @command.values['id']) if @command.verb == :delete
      @rotation&.check!
      reserve_history(confirmation, before)
    end
  rescue ActiveRecord::RecordNotUnique
    conflict!
  end

  def reserve_history(confirmation, before)
    history = JrcContactCenter::PabxPublication.where(account: @account, origin: @origin, resource: @resource, target: request_target)
    previous = history.order(:id).last
    conflict! if previous && %w[sending uncertain].include?(previous.state)

    review = signature(confirmation, before, previous)
    return review.merge(state: 'review') unless confirmation

    JrcContactCenter::ConfigurationRevision.check_token!(review[:revision], confirmation['revision'])
    history.create!(unit: @unit, scope_snapshot: @scope, actor_id: @member.user_id, operation: request_kind,
                    plan: receipt_plan.to_json, revision: review[:revision], state: 'sending')
  end

  def request_kind
    return 'delete' if @command.verb == :delete
    return 'create' if @command.verb == :post && @operation.identifiers.empty?

    'update'
  end

  def challenge(confirmation)
    now = Time.current.to_i
    return [now + 300, SecureRandom.hex(16)] unless confirmation

    expires = confirmation['expires']
    nonce = confirmation['nonce']
    conflict! unless expires.is_a?(Integer) && expires.between?(now, now + 300)
    conflict! unless nonce.is_a?(String) && nonce.match?(/\A[0-9a-f]{32}\z/)

    [expires, nonce]
  end

  def signature(confirmation, before, previous)
    expires, nonce = challenge(confirmation)

    material = [@origin, @identity, @member.id, @member.user_id, @unit.id, @unit.updated_at, @scope, @rule, @operation.id,
                @command.values, before&.fetch(:snapshot), previous&.id, expires, nonce]
    key = Rails.application.key_generator.generate_key('jrc/brd/operations/v1', 32)
    revision = OpenSSL::HMAC.hexdigest('SHA256', key, JrcContactCenter::ConfigurationRevision.content_token(material))
    { revision: revision, expires: expires, nonce: nonce }
  end
end
