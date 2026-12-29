# frozen_string_literal: true

# A review authorizes a single exact request. Do not persist the input,
# the provider response, credentials, or the upload, even in the audit trail.
module JrcContactCenter::BrdSubmission
  PROBES = {
    'C009' => 'C004', 'C017' => 'C014', 'C018' => 'C014', 'C023' => 'C021', 'C024' => 'C021',
    'C035' => 'C032', 'C041' => 'C038', 'C046' => 'C044', 'C047' => 'C044', 'C071' => 'C068',
    'C072' => 'C068', 'C083' => 'C080', 'C084' => 'C079', 'C091' => 'C089', 'C092' => 'C089',
    'C102' => 'C101', 'C103' => 'C101', 'A013' => 'A011', 'A014' => 'A011', 'A015' => 'A011',
    'A031' => 'A029', 'A032' => 'A029', 'A033' => 'A029', 'A046' => 'A043', 'A056' => 'A054',
    'A057' => 'A054', 'A105' => 'A103', 'A106' => 'A103', 'A107' => 'A103', 'A115' => 'A113', 'A116' => 'A113'
  }.freeze

  private

  def write(confirmation)
    remote do |client, mapping|
      before = observe(client, mapping)
      record = reserve_request(confirmation, before)
      next record unless confirmation

      submit(client, mapping, record)
    end
  end

  def observe(client, mapping)
    if @operation.id == 'C076'
      @batch = Pabx::BrdBatch.new(@command.values, mapping)
      return @batch.before(client)
    end
    if @operation.id == 'C082'
      @rotation = JrcContactCenter::BrdCredentialRotation.new(account: @account, user_id: @member.user_id, unit: @unit,
                                                             scope: @scope, origin: @origin, domain: @rule['self_service_sip_domain'])
      return @rotation.bind!(client, mapping, @command.values.fetch('id'))
    end

    id = PROBES[@operation.id]
    return unless id

    read_probe(client, mapping, id, @command.values.slice('id'))
  end

  def read_probe(client, mapping, id, input)
    request = Pabx::BrdTransport.new(Pabx::BrdOperations.new(id), input)
    data = client.perform_operation(request)
    result = Pabx::BrdResult.new(mapping, request).call(data)
    rows = result.fetch(:rows).select { |row| row['id'] == input['id'] }
    raise Pabx::Error, 'INVALID_RESPONSE' unless rows.one?

    { row: rows.first, snapshot: JrcContactCenter::ConfigurationRevision.content_token(data) }
  end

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
      history = JrcContactCenter::PabxPublication.where(account: @account, origin: @origin, resource: @resource, target: request_target)
      previous = history.order(:id).last
      conflict! if previous && %w[sending uncertain].include?(previous.state)
      review = signature(confirmation, before, previous)
      next review.merge(state: 'review') unless confirmation

      JrcContactCenter::ConfigurationRevision.check_token!(review[:revision], confirmation['revision'])
      history.create!(unit: @unit, scope_snapshot: @scope, actor_id: @member.user_id, operation: request_kind,
                      plan: receipt_plan.to_json, revision: review[:revision], state: 'sending')
    end
  rescue ActiveRecord::RecordNotUnique
    conflict!
  end

  def request_kind
    return 'delete' if @command.verb == :delete
    return 'create' if @command.verb == :post && @operation.identifiers.empty?

    'update'
  end

  def signature(confirmation, before, previous)
    now = Time.current.to_i
    expires = confirmation ? confirmation['expires'] : now + 300
    nonce = confirmation ? confirmation['nonce'] : SecureRandom.hex(16)
    conflict! unless expires.is_a?(Integer) && expires.between?(now, now + 300) && nonce.is_a?(String) && nonce.match?(/\A[0-9a-f]{32}\z/)

    material = [@origin, @identity, @member.id, @member.user_id, @unit.id, @unit.updated_at, @scope, @rule, @operation.id,
                @command.values, before&.fetch(:snapshot), previous&.id, expires, nonce]
    key = Rails.application.key_generator.generate_key('jrc/brd/operations/v1', 32)
    revision = OpenSSL::HMAC.hexdigest('SHA256', key, JrcContactCenter::ConfigurationRevision.content_token(material))
    { revision: revision, expires: expires, nonce: nonce }
  end

  def submit(client, mapping, record)
    state = send_once(client, mapping)
    record.update!(state: state)
    receipt = { state: state, receipt_id: record.id, checkable: checkable?(record, receipt_plan, targets(@operation)) }
    if @speech_reference
      AccountUser.uncached { current! }
      receipt[:speech_reference] = @speech_reference
    end
    receipt
  end

  def speech
    Pabx::BrdSpeech.new(origin: @origin, actor: @member.user_id, unit: @unit.id, scope: @scope)
  end

  def rotate_credential(reply)
    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      current!(lock: true)
      @rotation.apply!(reply)
    end
    'accepted'
  rescue Pundit::NotAuthorizedError, ActiveRecord::ActiveRecordError
    'uncertain'
  end

  def send_once(client, mapping)
    reply = client.perform_operation(@command)
    Pabx::BrdProjection.new(mapping).call(reply)
    @speech_reference = speech.issue(reply) if @operation.id == 'C054'
    return rotate_credential(reply) if @rotation
    return @batch.after(client) if @batch
    return 'accepted' unless PROBES.key?(@operation.id) && @command.verb != :delete

    observed = observe(client, mapping).fetch(:row)
    changes = @command.values.except('id')
    return 'accepted' if changes.empty?

    changes.all? { |key, value| observed[key] == value.to_s } ? 'confirmed' : 'accepted'
  rescue Pabx::Error
    'uncertain'
  end
end
