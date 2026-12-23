# frozen_string_literal: true

# No transaction spans HTTP. The reservation commits before the sole write.
# Only the read-only reconciliation endpoint can revisit an ambiguous result.
class JrcContactCenter::PabxPublisher < JrcContactCenter::PabxCatalogSync
  def options(unit_id: nil)
    authorize!
    return { state: 'disabled' } if ENV['JRC_BRD_PUBLISH_SCOPE'].blank? || !enabled? || !@account.telephony_integration

    access = start!
    units = active_units(access).order(:name, :id).filter_map do |unit|
      { id: unit.id, name: unit.name } if @contract.for_unit(unit)
    end
    return { state: 'disabled' } if units.empty?
    return { state: 'ready', units: units } unless unit_id

    select_unit!(access, unit_id)
    history = publications.order(id: :desc).limit(10).map { |entry| receipt(entry) }
    { state: 'ready', units: units, unit_id: unit_id, choices: @options.choices(@resource), history: history }
  end

  def submit(unit_id:, input:, confirmation: nil)
    select_unit!(start!, unit_id)
    plan = prepare(input)
    allowed!(plan)
    media = media_bytes(plan) if confirmation && plan['media']
    with_provider do |client, mapping|
      snapshot = Pabx::BrdPublicationProbe.new(client, mapping, plan).before
      result = reserve(unit_id, input, plan, snapshot, confirmation)
      next result unless confirmation

      dispatch(client, mapping, result, plan, media)
    end
  end

  def reconcile(unit_id:, publication_id:)
    select_unit!(start!, unit_id)
    record = publications.find(publication_id)
    return receipt(record) unless JrcContactCenter::PabxPublication::UNRESOLVED.include?(record.state)

    plan = JSON.parse(record.plan)
    with_provider do |client, mapping|
      observed = Pabx::BrdPublicationProbe.new(client, mapping, plan).after(record.external_id)
      finish(record, plan, observed, record.state, record.external_id)
    end
  end

  private

  def start!
    raise ActiveRecord::RecordNotFound unless JrcContactCenter::PabxPublication::RESOURCES.include?(@resource)

    access = authorize!
    raise Pundit::NotAuthorizedError unless enabled? && @account.telephony_integration

    prepare_source!(@account.telephony_integration)
    @contract = JrcContactCenter::PabxPublicationScope.new(@account.telephony_integration, @resource)
    access
  end

  def authorize!
    access = super
    raise Pundit::NotAuthorizedError unless access.policy.publish? && access.policy.administer?
    raise Pundit::NotAuthorizedError if JrcContactCenter::ModuleAccess.blocked?(@member, 'call_center')

    access
  end

  def select_unit!(access, id, lock: false)
    bind_unit(access, id, lock: lock)
    rule = JrcContactCenter::PabxPublicationScope.new(@account.telephony_integration, @resource).for_unit(@unit)
    raise Pundit::NotAuthorizedError unless rule

    @options = JrcContactCenter::PabxPublicationOptions.new(context: @context, unit: @unit, origin: @origin, scope: @scope,
                                                           rule: rule, access: access)
  end

  def locked(id)
    scope = @scope
    previous = @options.rule
    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      select_unit!(authorize_current!(lock: true), id, lock: true)
      conflict! unless @scope == scope && @options.rule == previous
      yield
    end
  end

  def allowed!(plan)
    action = plan['operation'] == 'create' ? 'create' : 'edit'
    forbidden = %w[call_center pabx].any? { |name| JrcContactCenter::ModuleAccess.blocked?(@member, name, action) }
    raise Pundit::NotAuthorizedError if forbidden
  end

  def publications
    JrcContactCenter::PabxPublication.where(account: @account, unit_id: @unit.id, resource: @resource, scope_snapshot: @scope, origin: @origin)
  end

  def prepare(input)
    JrcContactCenter::PabxPublicationPlan.new(@resource, @options, input).call
  end

  def with_provider(&block)
    Pabx::BrdInventory.new(@account).with_catalog(@account.telephony_integration, publication: true, &block)
  rescue Pabx::Error
    raise JrcContactCenter::OperationError.new('pabx_publication_unavailable', status: :bad_gateway)
  end

  def media_bytes(plan)
    media = plan.fetch('media')
    version = @options.media(media.fetch('asset'))
    blob = version.blob
    conflict! unless version.id == media['version'] && JrcContactCenter::PrivateAudioBlob.owned?(blob) && blob.byte_size == media['size']
    data = +''.b
    blob.download do |chunk|
      conflict! if data.bytesize + chunk.bytesize > media['size']
      data << chunk.b
    end
    conflict! unless data.bytesize == media['size'] && Digest::SHA256.hexdigest(data) == media['sha256']
    data
  end

  def target(plan)
    fields = plan.fetch('fields')
    natural = fields['ramal'] || fields['qId'] || fields['alias'] || fields['nome'] || fields['descricao']
    Digest::SHA256.hexdigest(plan['external_id'] ? "edit:#{plan['external_id']}" : "create:#{natural.to_s.downcase}")
  end

  def reserve(unit_id, input, plan, snapshot, confirmation)
    locked(unit_id) do
      conflict! unless prepare(input) == plan
      allowed!(plan)
      key = target(plan)
      previous = JrcContactCenter::PabxPublication.where(account: @account, origin: @origin, resource: @resource, target: key).order(:id).last
      conflict! if previous && JrcContactCenter::PabxPublication::UNRESOLVED.include?(previous.state)
      expires = confirmation ? confirmation[:expires] : Time.current.to_i + 300
      conflict! unless expires.is_a?(Integer) && expires.between?(Time.current.to_i, Time.current.to_i + 300)
      material = [@identity, @origin, @scope, @options.rule, @member.id, @unit.updated_at, plan, snapshot, expires, previous&.id]
      revision = OpenSSL::HMAC.hexdigest('SHA256', Rails.application.key_generator.generate_key('jrc/brd/publication/v1', 32),
                                         JrcContactCenter::ConfigurationRevision.content_token(material))
      next { state: 'review', expires: expires, revision: revision, operation: plan['operation'], unit_id: unit_id } unless confirmation

      JrcContactCenter::ConfigurationRevision.check_token!(revision, confirmation[:revision])
      publications.create!(actor_id: @member.user_id, operation: plan['operation'], target: key, revision: revision, scope_snapshot: @scope,
                           external_id: plan['external_id'], state: 'sending', plan: plan.to_json)
    end
  rescue ActiveRecord::RecordNotUnique
    conflict!
  end

  def dispatch(client, mapping, record, plan, media)
    probe = Pabx::BrdPublicationProbe.new(client, mapping, plan)
    result = client.deliver(Pabx::BrdCommand.new(plan, bytes: media))
    id = probe.response_id(result)
    return finish(record, plan, nil, 'uncertain', id) if result['error'].present? || result['success'] == false

    observed = probe.after(id)
    finish(record, plan, observed, 'accepted', id)
  rescue Pabx::Error, JrcContactCenter::OperationError => e
    rejected = !result && e.is_a?(Pabx::Error) && %w[FORBIDDEN INVALID_REQUEST INVALID_CREDENTIALS].include?(e.code)
    finish(record, plan, nil, rejected ? 'rejected' : 'uncertain', id || record.external_id)
  end

  def finish(record, plan, observation, fallback, id)
    locked(record.unit_id) do
      current = publications.lock.find(record.id)
      next receipt(current) unless JrcContactCenter::PabxPublication::UNRESOLVED.include?(current.state)

      if observation
        current.update!(state: 'confirmed', external_id: observation[:id])
        synchronize(plan, observation)
      elsif current.state == 'sending' && fallback != 'sending'
        current.update!(state: fallback, external_id: id)
      end
      receipt(current)
    end
  end

  def synchronize(plan, observation)
    return if @resource == 'queues'

    entry = entries.lock.find_by(external_id: observation[:id])
    if plan['source']
      return unless entry && !conflicts?(entry) && JrcContactCenter::ConfigurationRevision.token(entry) == plan['source']['revision']
    else
      return if entry
      entry = entries.new(unit: @unit, external_id: observation[:id], scope_snapshot: @scope)
    end
    return unless allowed?(entry)

    entry.update!(content: observation.to_json)
  end

  def receipt(row)
    { id: row.id, unit_id: row.unit_id, state: row.state, operation: row.operation, external_id: row.external_id,
      provider_applied: row.state == 'confirmed', at: row.updated_at.iso8601 }
  end
end
