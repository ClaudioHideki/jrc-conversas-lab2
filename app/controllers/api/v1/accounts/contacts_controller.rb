class Api::V1::Accounts::ContactsController < Api::V1::Accounts::BaseController
  include Sift
  sort_on :email, type: :string
  sort_on :name, internal_name: :order_on_name, type: :scope, scope_params: [:direction]
  sort_on :phone_number, type: :string
  sort_on :last_activity_at, internal_name: :order_on_last_activity_at, type: :scope, scope_params: [:direction]
  sort_on :created_at, internal_name: :order_on_created_at, type: :scope, scope_params: [:direction]
  sort_on :company_name, internal_name: :order_on_company_name, type: :scope, scope_params: [:direction]
  sort_on :city, internal_name: :order_on_city, type: :scope, scope_params: [:direction]
  sort_on :country, internal_name: :order_on_country_name, type: :scope, scope_params: [:direction]

  RESULTS_PER_PAGE = 15

  before_action :check_authorization
  before_action :set_current_page, only: [:index, :active, :search, :filter]
  before_action :fetch_contact, only: [:show, :update, :destroy, :avatar, :contactable_inboxes, :destroy_custom_attributes]
  before_action :set_include_contact_inboxes, only: [:index, :active, :search, :filter, :show, :update]

  before_action :set_directory_list, only: [:index, :search, :filter, :active]

  def index
    @contacts = fetch_contacts(resolved_contacts)
    @contacts_count = @contacts.total_count
  end

  def search
    render json: { error: 'Specify search string with parameter q' }, status: :unprocessable_entity if params[:q].blank? && return

    search_value = params[:q].strip
    contacts = Current.account.contacts.where(
      'name ILIKE :search OR email ILIKE :search OR phone_number ILIKE :search OR contacts.identifier LIKE :search',
      search: "%#{search_value}%"
    )
    contacts = contacts.or(Current.account.contacts.where(company_id: @directory_list.matching_company_ids(search_value))) if @directory_list
    phone_candidates = normalized_phone_candidates(search_value)
    if phone_candidates.any?
      normalized_phone_scope = Current.account.contacts.where(
        "REGEXP_REPLACE(phone_number, '[^0-9]', '', 'g') IN (?)",
        phone_candidates
      )
      contacts = contacts.or(normalized_phone_scope)
    end
    @contacts = fetch_contacts_with_has_more(directory_contacts(contacts))
  end

  def import
    render json: { error: I18n.t('errors.contacts.import.failed') }, status: :unprocessable_entity and return if params[:import_file].blank?

    ActiveRecord::Base.transaction do
      import = Current.account.data_imports.create!(data_type: 'contacts')
      import.import_file.attach(params[:import_file])
    end

    head :ok
  end

  def export
    column_names = params['column_names']
    filter_params = { :payload => params.permit!['payload'], :label => params.permit!['label'] }
    Account::ContactsExportJob.perform_later(Current.account.id, Current.user.id, column_names, filter_params)
    head :ok, message: I18n.t('errors.contacts.export.success')
  end

  # returns online contacts
  def active
    contacts = Current.account.contacts.where(id: ::OnlineStatusTracker
                  .get_available_contact_ids(Current.account.id))
    @contacts = fetch_contacts(directory_contacts(contacts))
    @contacts_count = @contacts.total_count
  end

  def show; end

  def filter
    result = ::Contacts::FilterService.new(Current.account, Current.user, params.permit!).perform
    contacts = directory_contacts(result[:contacts])
    @contacts_count = group_contact_scope(contacts).count
    @contacts = fetch_contacts(contacts)
  rescue CustomExceptions::CustomFilter::InvalidAttribute,
         CustomExceptions::CustomFilter::InvalidOperator,
         CustomExceptions::CustomFilter::InvalidQueryOperator,
         CustomExceptions::CustomFilter::InvalidValue => e
    render_could_not_create_error(e.message)
  end

  def contactable_inboxes
    service_desk_reply = params[:service_desk_reply] == 'true'
    address_fallback = service_desk_reply ? JrcServiceDesk::RequesterContactDetails.call(@contact) : {}
    inboxes = Contacts::ContactableInboxesService.new(contact: @contact, address_fallback: address_fallback).get
    @contactable_inboxes = inboxes.select { |entry| policy(entry[:inbox]).show? }
    return unless service_desk_reply

    @contactable_inboxes = @contactable_inboxes.filter_map do |entry|
      channel = JrcServiceDesk::ConversationReplyService.channel(entry[:inbox])
      entry.merge(service_desk_reply_channel: channel) if channel
    end
  end

  # TODO : refactor this method into dedicated contacts/custom_attributes controller class and routes
  def destroy_custom_attributes
    @contact.custom_attributes = @contact.custom_attributes.excluding(params[:custom_attributes])
    @contact.save!
  end

  def create
    ActiveRecord::Base.transaction do
      @contact = Current.account.contacts.new(permitted_params.except(:avatar_url))
      @contact.save!
      @contact_inbox = build_contact_inbox
      process_avatar_from_url
    end
  end

  def update
    return add_missing_address(:phone_number) if params.key?(:phone_number_if_missing)
    return add_missing_address(:email) if params.key?(:email_if_missing)

    @contact.assign_attributes(contact_update_params)
    @contact.save!
    process_avatar_from_url
  end

  def destroy
    if ::OnlineStatusTracker.get_presence(
      @contact.account.id, 'Contact', @contact.id
    )
      return render_error({ message: I18n.t('contacts.online.delete', contact_name: @contact.name.capitalize) },
                          :unprocessable_entity)
    end

    @contact.destroy!
    head :ok
  end

  def avatar
    @contact.avatar.purge if @contact.avatar.attached?
    @contact
  end

  private

  def add_missing_address(field)
    parameter = "#{field}_if_missing"
    email = field == :email
    address = email ? JrcCustomers::Identity.email(params[parameter]) : JrcCustomers::Identity.phone(params[parameter], country: 'BR')
    raise ActionController::ParameterMissing, parameter if address.blank?

    @contact.with_lock do
      next if @contact[field] == address
      if @contact[field].present?
        code = email ? 'contact_email_already_set' : 'contact_phone_already_set'
        next render_error({ code: code }, :conflict)
      end

      lookup = email ? { email: address } : { phone: address }
      if JrcCustomers::IdentityResolver.new(account: Current.account).call(**lookup, exclude_id: @contact.id).exists?
        @contact.errors.add(field, :taken)
        raise ActiveRecord::RecordInvalid, @contact
      end

      @contact.update!(field => address)
    end
  end

  # TODO: Move this to a finder class
  def resolved_contacts
    return @resolved_contacts if @resolved_contacts

    @resolved_contacts = Current.account.contacts.resolved_contacts(use_crm_v2: Current.account.feature_enabled?('crm_v2'))

    @resolved_contacts = @resolved_contacts.tagged_with(params[:labels], any: true) if params[:labels].present?
    @resolved_contacts = directory_contacts(@resolved_contacts)
    @resolved_contacts
  end

  def directory_contacts(contacts)
    contacts = group_contact_scope(contacts)
    contacts = @directory_list.filter(contacts, owner: params[:directory_owner_id], inbox_id: params[:directory_inbox_id]) if @directory_list
    return contacts if params[:directory_view].blank?

    if params[:directory_view] != 'people'
      authorize :directory, :access?, policy_class: JrcCustomers::DirectoryPolicy
    end
    JrcCustomers::ContactQuery.new(account: Current.account, scope: contacts, query: nil, view: params[:directory_view]).call
  end

  def set_directory_list
    return unless params[:directory] == 'true' && Current.user.is_a?(User)

    scope = Current.account.contacts.resolved_contacts(use_crm_v2: Current.account.feature_enabled?('crm_v2'))
    @directory_list = JrcCustomers::ContactDirectoryList.new(account: Current.account, actor: Current.user,
                                                          membership: Current.account_user, scope: group_contact_scope(scope))
  end

  def normalized_phone_candidates(value)
    digits = value.gsub(/[^0-9]/, '')
    return [] unless digits.length.between?(10, 13)

    candidates = [digits]
    candidates << digits.delete_prefix('55') if digits.start_with?('55') && digits.length.between?(12, 13)
    candidates << "55#{digits}" if digits.length.between?(10, 11)
    candidates.uniq
  end

  def set_current_page
    @current_page = params[:page] || 1
  end

  def fetch_contacts(contacts)
    # Build includes hash to avoid separate query when contact_inboxes are needed
    includes_hash = { avatar_attachment: [:blob] }
    includes_hash[:contact_inboxes] = { inbox: :channel } if @include_contact_inboxes

    filtrate(contacts)
      .order(id: :asc)
      .includes(includes_hash)
      .page(@current_page)
      .per(RESULTS_PER_PAGE)
  end

  def fetch_contacts_with_has_more(contacts)
    includes_hash = { avatar_attachment: [:blob] }
    includes_hash[:contact_inboxes] = { inbox: :channel } if @include_contact_inboxes

    # Calculate offset manually to fetch one extra record for has_more check
    offset = (@current_page.to_i - 1) * RESULTS_PER_PAGE
    results = filtrate(contacts)
              .order(id: :asc)
              .includes(includes_hash)
              .offset(offset)
              .limit(RESULTS_PER_PAGE + 1)
              .to_a

    @has_more = results.size > RESULTS_PER_PAGE
    results = results.first(RESULTS_PER_PAGE) if @has_more
    @contacts_count = results.size
    results
  end

  def build_contact_inbox
    return if params[:inbox_id].blank?

    inbox = Current.account.inboxes.find(params[:inbox_id])
    ContactInboxBuilder.new(
      contact: @contact,
      inbox: inbox,
      source_id: params[:source_id]
    ).perform
  end

  def permitted_params
    params.permit(:name, :identifier, :email, :phone_number, :avatar, :blocked, :avatar_url, additional_attributes: {}, custom_attributes: {})
  end

  def contact_custom_attributes
    return @contact.custom_attributes.merge(permitted_params[:custom_attributes]) if permitted_params[:custom_attributes]

    @contact.custom_attributes
  end

  def contact_additional_attributes
    return @contact.additional_attributes.merge(permitted_params[:additional_attributes]) if permitted_params[:additional_attributes]

    @contact.additional_attributes
  end

  def contact_update_params
    permitted_params.except(:custom_attributes, :avatar_url)
                    .merge({ custom_attributes: contact_custom_attributes })
                    .merge({ additional_attributes: contact_additional_attributes })
  end

  def set_include_contact_inboxes
    @include_contact_inboxes = if params[:include_contact_inboxes].present?
                                 params[:include_contact_inboxes] == 'true'
                               else
                                 true
                               end
  end

  def fetch_contact
    contact_scope = group_contact_scope(Current.account.contacts)
    contact_scope = contact_scope.includes(contact_inboxes: [:inbox]) if @include_contact_inboxes
    @contact = contact_scope.find(params[:id])
  end

  def group_contact_scope(contacts)
    JrcBroker::GroupContactAccess.new(account: Current.account, user: Current.user || @resource)
                                .restrict(contacts, for_read: %w[index show search active].include?(action_name))
  end

  def process_avatar_from_url
    ::Avatar::AvatarFromUrlJob.perform_later(@contact, params[:avatar_url]) if params[:avatar_url].present?
  end

  def render_error(error, error_status)
    render json: error, status: error_status
  end
end

Api::V1::Accounts::ContactsController.prepend(JrcCustomers::ReviewedContactImports)
Api::V1::Accounts::ContactsController.prepend_mod_with('Api::V1::Accounts::ContactsController')
