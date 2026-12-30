# frozen_string_literal: true

# A review authorizes a single exact request. Do not persist the input,
# the provider response, credentials, or the upload, even in the audit trail.
module JrcContactCenter::BrdSubmission
  include JrcContactCenter::BrdReservation
  include JrcContactCenter::BrdDidImport

  PROBES = {
    'C009' => 'C004', 'C017' => 'C014', 'C018' => 'C014', 'C023' => 'C021', 'C024' => 'C021',
    'C035' => 'C032', 'C041' => 'C038', 'C046' => 'C044', 'C047' => 'C044', 'C071' => 'C068',
    'C072' => 'C068', 'C083' => 'C080', 'C084' => 'C079', 'C091' => 'C089', 'C092' => 'C089',
    'C102' => 'C101', 'C103' => 'C101', 'A013' => 'A011', 'A014' => 'A011', 'A015' => 'A011',
    'A031' => 'A029', 'A032' => 'A029', 'A033' => 'A029', 'A046' => 'A043',
    'A105' => 'A103', 'A106' => 'A103', 'A107' => 'A103', 'A115' => 'A113', 'A116' => 'A113'
  }.freeze

  private

  def write(confirmation)
    receipt = remote do |client, mapping|
      before = observe(client, mapping)
      record = reserve_request(confirmation, before)
      next record unless confirmation

      submit(client, mapping, record)
    end
    receipt[:imported] = import_created_did if @operation.id == 'A055' && receipt[:state] == 'confirmed'
    receipt
  end

  def observe(client, mapping)
    if Pabx::BrdOperatorProbe::DIDS.include?(@operation.id) || Pabx::BrdOperatorProbe::CONTEXTS.include?(@operation.id)
      @operator_probe = Pabx::BrdOperatorProbe.new(client, mapping, @command)
      return @operator_probe.before
    end

    if @operation.id == 'C076'
      @batch = Pabx::BrdBatch.new(@command.values, mapping)
      return @batch.before(client)
    end
    if @operation.id == 'C082'
      @rotation = JrcContactCenter::BrdCredentialRotation.new(
        account: @account, user_id: @member.user_id, unit: @unit,
        source: { scope: @scope, origin: @origin }, domain: @rule['self_service_sip_domain']
      )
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
    process_reply(client, mapping, reply)
  rescue Pabx::Error
    'uncertain'
  end

  def process_reply(client, mapping, reply)
    @speech_reference = speech.issue(reply) if @operation.id == 'C054'
    return @operator_probe.after(reply) if @operator_probe
    return rotate_credential(reply) if @rotation
    return @batch.after(client) if @batch
    return 'accepted' unless PROBES.key?(@operation.id) && @command.verb != :delete

    compare_readback(client, mapping)
  end

  def compare_readback(client, mapping)
    observed = observe(client, mapping).fetch(:row)
    changes = @command.values.except('id')
    return 'accepted' if changes.empty?

    changes.all? { |key, value| observed[key] == value.to_s } ? 'confirmed' : 'accepted'
  end
end
