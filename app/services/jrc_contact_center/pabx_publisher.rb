# frozen_string_literal: true

# No transaction spans HTTP. The reservation commits before the sole write.
# Only the read-only reconciliation endpoint can revisit an ambiguous result.
class JrcContactCenter::PabxPublisher < JrcContactCenter::PabxCatalogSync
  # Never include a password or authentication identity in a revision or audit.
  def self.sip_revision(row)
    JrcContactCenter::ConfigurationRevision.content_token(
      [row.account_id, row.id, row.user_id, row.extension, row.enabled?, row.updated_at.iso8601(6)]
    )
  end

  def set_access(id, revision, enabled)
    raise Pundit::NotAuthorizedError unless @resource == 'extensions' && [true, false].include?(enabled)

    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      authorize!
      allowed!('operation' => 'update')
      row = @account.sip_credentials.lock.find(id)
      conflict! unless self.class.sip_revision(row) == revision && row.enabled? != enabled
      before = row.enabled?
      row.update!(enabled: enabled)
      audit_sip(row, 'update', 'enabled' => [before, enabled])
      { state: 'confirmed', credential_id: id, enabled: enabled }
    end
  end

  def options(unit_id: nil, display_did: false)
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
    choices = @options.choices(@resource, display_did: display_did)
    { state: 'ready', units: units, unit_id: unit_id, choices: choices, history: history }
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
    allowed!(plan)
    # A missing row alone cannot prove an unacknowledged destructive request succeeded.
    return receipt(record) if plan['operation'] == 'delete' && record.state != 'accepted'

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
    action = { 'delete' => 'delete', 'create' => 'create', 'update' => 'edit' }.fetch(plan.fetch('operation'))
    forbidden = %w[call_center pabx].any? { |name| JrcContactCenter::ModuleAccess.blocked?(@member, name, action) }
    raise Pundit::NotAuthorizedError if forbidden
  end

  def publications
    JrcContactCenter::PabxPublication.where(account: @account, unit_id: @unit.id, resource: @resource, scope_snapshot: @scope, origin: @origin)
  end

  def prepare(input)
    return deletion(input) if input.key?('remove')

    JrcContactCenter::PabxPublicationPlan.new(@resource, @options, input).call
  end

  def audit_sip(row, action, changes)
    Audited.audit_class.create!(auditable: row, associated: @account, user: @context.fetch(:user),
                                action: action, comment: 'jrc_contact_center_extension_v1', audited_changes: changes)
  end

  def catalog_deletion(input)
    raise Pundit::NotAuthorizedError unless input['remove'] == true

    source = @options.option(@resource, input.fetch('source'))
    raise Pundit::NotAuthorizedError if source['deletable'] == false

    conflict! unless source.fetch('external_id') == input['confirm_id'] && source.fetch('revision') == input['catalog_revision']
    plan = { 'operation' => 'delete', 'resource' => @resource, 'source' => source, 'external_id' => source.fetch('external_id'),
             'fields' => {}, 'links' => [] }
    plan['number'] = JSON.parse(@options.entries('numbers').find(source.fetch('id')).content).fetch('did') if @resource == 'numbers'
    plan
  end

  def deletion(input)
    return catalog_deletion(input) if %w[ivr numbers].include?(@resource)

    raise Pundit::NotAuthorizedError unless @resource == 'extensions' && input['remove'] == true

    source = @options.option('extensions', input.fetch('source'))
    number = source.fetch('name')
    conflict! unless number.match?(/\A[0-9]{3,4}\z/) && input['extension'] == number && input['credential_id'].to_s.match?(/\A[1-9]\d{0,17}\z/)
    row = @account.sip_credentials.find(input['credential_id'])
    conflict! unless input['credential_revision'] == self.class.sip_revision(row)
    technical = Pabx::Settings.new(@account.telephony_integration).identity(number)
    conflict! unless row.extension == technical
    conflict! if @account.sip_credentials.where(extension: [row.extension, number]).where.not(id: row.id).exists?
    { 'operation' => 'delete', 'resource' => 'extensions', 'source' => source, 'external_id' => source.fetch('external_id'),
      'fields' => {}, 'links' => [], 'sip_id' => row.id, 'sip_number' => row.extension, 'sip_revision' => input['credential_revision'] }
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
      @account.sip_credentials.lock.find(plan['sip_id']) if plan['sip_id']
      conflict! unless prepare(input) == plan.except('retained')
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

    if plan['operation'] == 'delete' && !Pabx::BrdCommand.deletion_confirmed?(@resource, result)
      return finish(record, plan, nil, 'uncertain', id)
    end
    acknowledged = plan['operation'] == 'delete'
    observed = probe.after(id)
    finish(record, plan, observed, 'accepted', id)
  rescue Pabx::Error, JrcContactCenter::OperationError => e
    return finish(record, plan, nil, 'accepted', id) if acknowledged

    rejected = !result && e.is_a?(Pabx::Error) && %w[FORBIDDEN INVALID_REQUEST INVALID_CREDENTIALS].include?(e.code)
    finish(record, plan, nil, rejected ? 'rejected' : 'uncertain', id || record.external_id)
  end

  def finish(record, plan, observation, fallback, id)
    locked(record.unit_id) do
      current = publications.lock.find(record.id)
      next receipt(current) unless JrcContactCenter::PabxPublication::UNRESOLVED.include?(current.state)

      if plan['operation'] == 'delete' && observation
        allowed!(plan)
        remove_local!(plan)
      end
      if observation
        current.update!(state: 'confirmed', external_id: observation[:id])
        synchronize(plan, observation) unless plan['operation'] == 'delete'
      elsif current.state == 'sending' && fallback != 'sending'
        current.update!(state: fallback, external_id: id)
      end
      receipt(current)
    end
  end

  def remove_local!(plan)
    entry = @options.entries(@resource).lock.find(plan.fetch('source').fetch('id'))
    conflict! unless entry.external_id == plan['external_id'] &&
                     JrcContactCenter::ConfigurationRevision.token(entry) == plan['source']['revision']
    return entry.destroy! if %w[ivr numbers].include?(@resource)

    row = @account.sip_credentials.lock.find(plan.fetch('sip_id'))
    conflict! unless self.class.sip_revision(row) == plan['sip_revision']
    conflict! unless row.extension == Pabx::Settings.new(@account.telephony_integration).identity(plan['source']['name'])
    audit_sip(row, 'destroy', 'enabled' => [row.enabled?, nil], 'user_id' => [row.user_id, nil])
    row.destroy!
    entry.destroy!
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
