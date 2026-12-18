Rails.application.routes.draw do
  draw :jrc_operations
  draw :jrc_approvals
  draw :jrc_operator
  draw :jrc_contact_center
  get '/flows/portal(/:public_id)', to: 'jrc_flows/portal#show'
  post '/jrc_flows/events/:public_id', to: 'jrc_flows/events#create'
  # AUTH STARTS
  mount_devise_token_auth_for 'User', at: 'auth', controllers: {
    confirmations: 'devise_overrides/confirmations',
    passwords: 'devise_overrides/passwords',
    sessions: 'devise_overrides/sessions',
    token_validations: 'devise_overrides/token_validations',
    omniauth_callbacks: 'devise_overrides/omniauth_callbacks'
  }, via: [:get, :post]

  draw :jrc_requester_portal
  draw :jrc_culture

  post 'resend_confirmation', to: 'auth/resend_confirmations#create'

  ## renders the frontend paths only if its not an api only server
  if ActiveModel::Type::Boolean.new.cast(ENV.fetch('CW_API_ONLY_SERVER', false))
    root to: 'api#index'
  else
    root to: 'dashboard#index'

    get '/app', to: 'dashboard#index'
    get '/app/*params', to: 'dashboard#index'
    get '/app/accounts/:account_id/settings/inboxes/new/twitter', to: 'dashboard#index', as: 'app_new_twitter_inbox'
    get '/app/accounts/:account_id/settings/inboxes/new/microsoft', to: 'dashboard#index', as: 'app_new_microsoft_inbox'
    get '/app/accounts/:account_id/settings/inboxes/new/instagram', to: 'dashboard#index', as: 'app_new_instagram_inbox'
    get '/app/accounts/:account_id/settings/inboxes/new/tiktok', to: 'dashboard#index', as: 'app_new_tiktok_inbox'
    get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_twitter_inbox_agents'
    get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_email_inbox_agents'
    get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_instagram_inbox_agents'
    get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_tiktok_inbox_agents'
    get '/app/accounts/:account_id/settings/inboxes/:inbox_id', to: 'dashboard#index', as: 'app_instagram_inbox_settings'
    get '/app/accounts/:account_id/settings/inboxes/:inbox_id', to: 'dashboard#index', as: 'app_tiktok_inbox_settings'
    get '/app/accounts/:account_id/settings/inboxes/:inbox_id', to: 'dashboard#index', as: 'app_email_inbox_settings'
    get '/app/accounts/:account_id/onboarding/inbox-setup', to: 'dashboard#index', as: 'app_onboarding_inbox_setup'

    resource :widget, only: [:show]
    namespace :survey do
      resources :responses, only: [:show]
    end
    resource :slack_uploads, only: [:show]
  end

  get '/health', to: 'health#show'
  get '/api', to: 'api#index'
  namespace :api, defaults: { format: 'json' } do
    namespace :v1 do
      scope 'accounts/:account_id/jrc_flow_delegation', module: 'accounts', controller: 'jrc_flow_delegation' do
        get 'configuration', action: :configuration
        put 'configuration', action: :configure
        post 'registration', action: :register
        delete 'registration/:id', action: :revoke_registration
        post 'sessions', action: :create_session
        delete 'sessions/:id', action: :close_session
        get 'sessions/:session_id/editor-context', action: :editor_context
        post 'installations', action: :claim_installation
        delete 'installations/:id', action: :revoke_installation
        scope 'sessions/:session_id/flows' do
          get '', action: :editor, defaults: { editor_operation: 'list' }
          post '', action: :editor, defaults: { editor_operation: 'create' }
          post 'import-preview', action: :editor, defaults: { editor_operation: 'import_preview' }
          get 'targets', action: :editor, defaults: { editor_operation: 'targets' }
          get 'status', action: :editor, defaults: { editor_operation: 'status' }
          get 'nodes', action: :editor, defaults: { editor_operation: 'nodes' }
          get 'integrations/:id/cutover', action: :editor, defaults: { editor_operation: 'cutover_get' }
          post 'integrations/:id/cutover/prepare', action: :editor, defaults: { editor_operation: 'cutover_prepare' }
          post 'integrations/:id/cutover/reconcile', action: :editor, defaults: { editor_operation: 'cutover_reconcile' }
          get ':id/http-credentials', action: :editor, defaults: { editor_operation: 'http_catalog' }
          get ':id/subflow-catalog', action: :editor, defaults: { editor_operation: 'subflow_catalog' }
          get ':id/ai-credentials', action: :editor, defaults: { editor_operation: 'ai_catalog' }
          get ':id/handoff-connections', action: :editor, defaults: { editor_operation: 'handoff_connections' }
          get ':id/local-handoff-channels', action: :editor, defaults: { editor_operation: 'local_handoff_channels' }
          get ':id/integrations/:target_id/attendance-catalog', action: :editor, defaults: { editor_operation: 'handoff_catalog' }
          get ':id/channels/:target_id/local-attendance-catalog', action: :editor, defaults: { editor_operation: 'local_handoff_catalog' }
          post ':id/channels/:channel_id/media', action: :upload_media
          get ':id/channels/:target_id/box-routing', action: :editor, defaults: { editor_operation: 'box_routing' }
          put ':id/channels/:target_id/box-routing', action: :editor, defaults: { editor_operation: 'save_box_routing' }
          get ':id/resource-channels', action: :editor, defaults: { editor_operation: 'resource_channels' }
          get ':id/channels/:target_id/action-catalog', action: :editor, defaults: { editor_operation: 'action_catalog' }
          post ':id/channels/:target_id/action-resources', action: :editor, defaults: { editor_operation: 'save_action_resource' }
          get ':id/channels/:target_id/media', action: :editor, defaults: { editor_operation: 'media_catalog' }
          post ':id/channels/:target_id/media/:resource_id/revoke', action: :editor, defaults: { editor_operation: 'revoke_media' }
          get ':id/executions', action: :editor, defaults: { editor_operation: 'executions' }
          get ':id/executions/:target_id', action: :editor, defaults: { editor_operation: 'execution' }
          get ':id', action: :editor, defaults: { editor_operation: 'get' }
          put ':id', action: :editor, defaults: { editor_operation: 'save' }
          get ':id/scope', action: :editor, defaults: { editor_operation: 'scope' }
          post ':id/validate', action: :editor, defaults: { editor_operation: 'validate' }
          post ':id/simulate', action: :editor, defaults: { editor_operation: 'simulate' }
          post ':id/publish', action: :editor, defaults: { editor_operation: 'publish' }
          get ':id/versions', action: :editor, defaults: { editor_operation: 'versions' }
          post ':id/bindings', action: :editor, defaults: { editor_operation: 'bind' }
        end
      end
      post 'jrc_flow_native/ownership/fence', to: 'jrc_flow_ownership#fence'
      post 'jrc_flow_native/ownership/observe', to: 'jrc_flow_ownership#observe'
      post 'jrc_flow_native/ownership/retire', to: 'jrc_flow_ownership#retire'
      post 'jrc_flow_native/ownership/rollback', to: 'jrc_flow_ownership#rollback'
      post 'jrc_flow_native/introspect', to: 'jrc_flow_native#introspect'
      post 'jrc_flow_native/registration-challenge', to: 'jrc_flow_native#registration_challenge'
      post 'jrc_flow_native/installation-challenge', to: 'jrc_flow_native#installation_challenge'
      # ----------------------------------
      # start of account scoped api routes
      resources :accounts, only: [:create, :show, :update] do
        member do
          post :update_active_at
          get :cache_keys
        end

        scope module: :accounts do
          # JRC Service Desk CP4: all endpoints inherit the native Account authentication.
          namespace :jrc_service_desk do
            get 'establishments', to: 'establishments#index'
            get 'knowledge', to: 'knowledge#index'
            # Incidents/problems: contextual workspace over the existing native records.
            get 'case_workspaces', to: 'case_workspaces#index'
            post 'case_workspaces', to: 'case_workspaces#create'
            get 'case_workspaces/:case_id', to: 'case_workspaces#show'
            post 'case_workspaces/:case_id/commands', to: 'case_workspaces#command'
            get 'case_workspaces/:case_id/related', to: 'case_workspaces#related'
            get 'case_workspaces/:case_id/resources', to: 'case_workspaces#resources'
            get 'case_workspaces/:case_id/resource_options', to: 'case_workspaces#resource_options'
            get 'case_workspaces/:case_id/entries', to: 'case_workspaces#entries'
            get 'case_workspaces/:case_id/entries/:entry_id/attachments/:attachment_id', to: 'case_workspaces#attachment'
            get 'board', to: 'cockpit#board'
            patch 'incidents/:incident_id', to: 'cockpit#update_incident'
            get 'reports', to: 'dashboard#report'
            # CP6-D01: structural authority is separate from ticket access.
            get 'structure/context', to: 'structure#context'
            get 'structure/members', to: 'structure#members'
            get 'structure/assignees', to: 'structure#assignees'
            %w[operator_companies units unit_memberships].each do |structural_resource|
              scope "structure/#{structural_resource}", defaults: { resource: structural_resource } do
                get '/', to: 'structure#index'
                post '/', to: 'structure#create'
                get ':id/receipts/:audit_id', to: 'structure#receipt'
                get ':id', to: 'structure#show'
                patch ':id', to: 'structure#update'
              end
            end
            # CP6: finite, authorized administrative catalogue. No structural bootstrap or deletion.
            get 'configuration/portal_options', to: 'configuration#portal_options'
            scope 'configuration/:resource', constraints: { resource: /queues|categories|ticket_types|priorities|statuses|services/ } do
              get '/', to: 'configuration#index'
              post '/', to: 'configuration#create'
              get '/:id/receipts/:audit_id', to: 'configuration#receipt'
              get '/:id', to: 'configuration#show'
              patch '/:id', to: 'configuration#update'
            end
            get 'automation_drafts', to: 'automation_drafts#show'
            resources :automation_publications, only: [:index, :show, :create] do
              post :preview, on: :collection
              get :options, on: :collection
            end
            put 'automation_drafts', to: 'automation_drafts#update'
            get 'queue_policy_versions', to: 'automation_drafts#queue_versions'
            get 'automation_insights/ola', to: 'automation_insights#ola'
            get 'automation_insights/clock_alerts', to: 'automation_insights#clock_alerts'
            post 'automation_insights/clock_alerts/retry', to: 'automation_insights#retry_clock_alert'
            get 'automation_insights/notifications', to: 'automation_insights#notifications'
            post 'closure_revisions/enqueue', to: 'closure_revisions#enqueue'
            post 'closure_revisions/resume_async', to: 'closure_revisions#resume_async'
            get 'closure_revisions/versions', to: 'closure_revisions#versions'
            post 'closure_revisions/proposal', to: 'closure_revisions#proposal'
            get 'closure_revisions', to: 'closure_revisions#index'
            post 'closure_revisions/preview', to: 'closure_revisions#preview'
            post 'closure_revisions', to: 'closure_revisions#create'
            get 'closure_revisions/result', to: 'closure_revisions#result'
            post 'closure_revisions/resume', to: 'closure_revisions#resume'
            resources :lifecycle_policies, only: [:index, :show, :create]
            resources :service_definitions, only: [:index, :show, :create]
            get 'ui_context', to: 'ui_context#show'
            get 'operational_rules', to: 'operational_rules#index'
            post 'operational_rules', to: 'operational_rules#create'
            get 'intake_options', to: 'operational_rules#intake_options'
            get 'operational_reports', to: 'operational_reports#show'
            get 'operational_reports/export', to: 'operational_reports#export'
            get 'managerial_reports', to: 'managerial_reports#show'
            get 'managerial_reports/options', to: 'managerial_reports#options'
            resources :managerial_report_exports, only: [:index, :create] do
              get :download, on: :member
            end
            resources :report_exports, only: [:index, :create] do
              get :download, on: :member
            end
            get 'satisfaction_reports', to: 'satisfaction_reports#show'
            get 'satisfaction_reports/export', to: 'satisfaction_reports#export'
            get 'automatic_surveys/:unit_id', to: 'automatic_surveys#show'
            patch 'automatic_surveys/:unit_id', to: 'automatic_surveys#update'
            get 'automatic_surveys/:unit_id/company_policy/:company_id', to: 'automatic_surveys#company_policy'
            patch 'automatic_surveys/:unit_id/company_policy/:company_id', to: 'automatic_surveys#update_company_policy'
            get 'automatic_surveys/:unit_id/links', to: 'automatic_surveys#links'
            delete 'automatic_surveys/:unit_id/links/:survey_id', to: 'automatic_surveys#revoke_link'
            post 'automatic_surveys/:unit_id/links/:survey_id/retry', to: 'automatic_surveys#retry_link'
            get 'recurrence_suggestions', to: 'incident_batches#suggestions'
            post 'incidents/:incident_id/batch_preview', to: 'incident_batches#preview'
            post 'incidents/:incident_id/batches', to: 'incident_batches#create'
            get 'incidents/:incident_id/batch_result', to: 'incident_batches#result'
            get 'dashboard', to: 'dashboard#show'
            get 'tickets/:id/cockpit', to: 'cockpit#show'
            post 'tickets/:id/evaluate_clocks', to: 'cockpit#evaluate_clocks'
            post 'tickets/:id/sla_snapshots', to: 'sla_snapshots#create'
            get 'tickets/:id/sla_snapshots/:snapshot_id', to: 'sla_snapshots#show'
            get 'tickets/:id/composer_options', to: 'communication#composer_options'
            get 'tickets/:id/recipient_preferences', to: 'communication#recipient_preferences'
            patch 'tickets/:id/recipient_preferences', to: 'communication#update_recipient_preferences'
            post 'tickets/:id/interaction_preview', to: 'communication#preview'
            get 'tickets/:id/timeline', to: 'communication#timeline'
            get 'tickets/:id/timeline/:kind/:record_id/attachments/:attachment_id', to: 'communication#timeline_attachment'
            post 'tickets/:id/notification_deliveries/:delivery_id/resend_preview', to: 'communication#resend_preview'
            post 'tickets/:id/notification_deliveries/:delivery_id/resend', to: 'communication#resend'
            post 'tickets/:id/notification_deliveries/:delivery_id/reconcile', to: 'communication#reconcile'
            get 'tickets/:id/export', to: 'cockpit#export'
            post 'tickets/:id/interactions', to: 'cockpit#add_interaction'
            post 'tickets/:id/tasks', to: 'cockpit#create_task'
            patch 'tickets/:id/tasks/:record_id', to: 'cockpit#update_task'
            delete 'tickets/:id/tasks/:record_id', to: 'cockpit#destroy_task'
            patch 'tickets/:id/notes/:record_id', to: 'tickets#update_note'
            delete 'tickets/:id/notes/:record_id', to: 'tickets#destroy_note'
            delete 'tickets/:id/notes/:record_id/attachments/:attachment_id', to: 'tickets#destroy_attachment'
            post 'tickets/:id/approvals', to: 'cockpit#request_approval'
            post 'tickets/:id/approvals/:record_id/decision', to: 'cockpit#decide_approval'
            post 'tickets/:id/approvals/:record_id/escalate', to: 'cockpit#escalate_approval'
            get 'resources', to: 'resources#index'
            post 'resources', to: 'resources#create'
            get 'resources/export', to: 'resources#export'
            get 'resources/categories', to: 'asset_categories#index'
            post 'resources/categories', to: 'asset_categories#create'
            patch 'resources/categories/:category_id', to: 'asset_categories#update'
            post 'resources/import/preview', to: 'asset_imports#preview'
            post 'resources/import/jrc', to: 'asset_imports#import_jrc'
            post 'resources/import/confirm', to: 'asset_imports#confirm'
            post 'resources/import/review', to: 'asset_imports#review'
            get 'resources/import/batches', to: 'asset_imports#batches'
            post 'resources/import/batches/:batch_id/reverse', to: 'asset_imports#reverse'
            get 'resources/:resource_id', to: 'resources#show'
            patch 'resources/:resource_id', to: 'resources#update'
            delete 'resources/:resource_id', to: 'resources#destroy'
            post 'resources/:resource_id/tickets', to: 'resources#link_tickets'
            post 'resources/:resource_id/stock_movements', to: 'resources#move_stock'
            get 'resources/:resource_id/asset_files', to: 'asset_files#index'
            post 'resources/:resource_id/asset_files', to: 'asset_files#create'
            get 'resources/:resource_id/asset_files/:attachment_id', to: 'asset_files#show'
            delete 'resources/:resource_id/tickets/:ticket_id', to: 'resources#unlink_ticket'
            get 'tickets/:id/notes/:record_id/attachments/:attachment_id', to: 'cockpit#attachment'
            post 'claim_next', to: 'cockpit#claim_next'
            post 'incidents', to: 'cockpit#create_incident'
            get 'incidents/:incident_id', to: 'cockpit#show_incident'
            post 'notification_policies', to: 'cockpit#publish_notification_policy'
            get 'notification_policies', to: 'communication#notification_policies'
            get 'catalogue_form', to: 'catalogue_forms#show'
            resources :requester_people, only: [:index, :show, :create] do
              patch :link, on: :member
            end
            %w[queues priorities categories ticket_types statuses units operator_companies assignees requesters teams
               contracts].each do |resource|
              get resource, to: 'lookups#index', defaults: { resource: resource }
            end
            resources :tickets, only: [:index, :show, :create, :update, :destroy] do
              member do
                get 'lifecycle', to: 'lifecycle#show'
                post 'lifecycle', to: 'lifecycle#create'
                get 'lifecycle/transitions/:transition_id', to: 'lifecycle#transition'
                post :assign
                post 'transfer', to: 'tickets#transfer'
                get 'customer_context', to: 'native_context#customer'
                get 'conversations/:record_id/navigation', to: 'native_context#conversation_navigation'
                post :work_status
                post 'notes', to: 'tickets#add_note'
                post 'conversations', to: 'tickets#link_conversation'
                get 'reply_identity', to: 'reply_identities#show'
                post 'reply_identity', to: 'reply_identities#create'
                delete 'reply_identity', to: 'reply_identities#destroy'
                get 'notes/:record_id', to: 'tickets#related_item', defaults: { kind: 'notes' }
                get 'conversations/:record_id', to: 'tickets#related_item', defaults: { kind: 'conversations' }
                %w[notes events sla conversations status_options].each do |kind|
                  get kind, to: 'tickets#related', defaults: { kind: kind }
                end
              end
            end
          end
          namespace :actions do
            resource :contact_merge, only: [:create]
          end
          resource :bulk_actions, only: [:create]
          resource :onboarding, only: [:update] do
            get :help_center_generation
          end
          resources :agents, only: [:index, :create, :update, :destroy] do
            post :bulk_create, on: :collection
          end
          resources :sip_credentials, only: [:index, :update, :destroy], param: :user_id do
            get :me, on: :collection
          end
          resources :jrc_meetings, only: [:index, :create, :update, :destroy] do
            post :start, on: :member
            match :moderator_invite, on: :member, via: [:post, :patch, :delete]
            get :minutes_recordings, on: :member
            get 'minutes/:record_id', to: 'jrc_meetings#show_minutes', on: :member, as: :show_minutes
            get 'minutes/:record_id/pdf', to: 'jrc_meetings#minutes_pdf', on: :member, as: :minutes_pdf
            post 'minutes/:record_id', to: 'jrc_meetings#create_minutes', on: :member, as: :create_minutes
          end
          resources :video_conference_settings, only: [:index, :update, :destroy], param: :user_id do
            get :me, on: :collection
          end
          resource :call_history, only: :show, controller: :call_history
          resource :telephony_integration, only: [:show, :update], controller: :telephony_integration do
            post :test_connection
            post :synchronize
          end
          get 'call_history/:id/recording', to: 'call_history#recording', as: :call_history_recording
          get 'call_history/:id/playback', to: 'call_history#playback'
          get 'call_history/:id/recording_metadata', to: 'call_history#recording_metadata'
          resources :call_quality_analyses, only: [:index, :create]
          namespace :captain do
            resource :preferences, only: [:show, :update]
            resources :assistants do
              member do
                post :playground
                get :metrics
                get :faq_stats
                get :summary
                get :drilldown
              end
              collection do
                get :tools
              end
              resources :inboxes, only: [:index, :create, :destroy], param: :inbox_id
              resources :scenarios
            end
            resources :agent_sessions, only: [:show]
            resources :assistant_responses
            resources :faq_suggestions, only: [:index, :show, :update] do
              post :approve, on: :member
              post :dismiss, on: :member
            end
            resources :message_reports, only: [:create]
            resources :bulk_actions, only: [:create]
            resources :copilot_threads, only: [:index, :create] do
              resources :copilot_messages, only: [:index, :create]
            end
            resources :custom_tools do
              post :test, on: :collection
            end
            resources :documents, only: [:index, :show, :create, :destroy] do
              post :sync, on: :member
            end
            resource :tasks, only: [], controller: 'tasks' do
              post :rewrite
              post :summarize
              post :reply_suggestion
              post :label_suggestion
              post :follow_up
            end
          end
          resource :saml_settings, only: [:show, :create, :update, :destroy]
          resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
            delete :avatar, on: :member
            post :reset_access_token, on: :member
            post :reset_secret, on: :member
          end
          resources :contact_inboxes, only: [] do
            collection do
              post :filter
            end
          end
          resources :assignable_agents, only: [:index]
          resource :audit_logs, only: [:show]
          resources :callbacks, only: [] do
            collection do
              post :register_facebook_page
              get :register_facebook_page
              post :facebook_pages
              post :reauthorize_page
            end
          end
          resources :canned_responses, only: [:index, :create, :update, :destroy] do
            member { post :preview; get :file; post :deliver }
          end
          resources :automation_rules, only: [:index, :create, :show, :update, :destroy] do
            post :clone
          end
          resources :macros, only: [:index, :create, :show, :update, :destroy] do
            post :execute, on: :member
          end
          resources :sla_policies, only: [:index, :create, :show, :update, :destroy]
          resources :custom_roles, only: [:index, :create, :show, :update, :destroy]
          resources :agent_capacity_policies, only: [:index, :create, :show, :update, :destroy] do
            scope module: :agent_capacity_policies do
              resources :users, only: [:index, :create, :destroy]
              resources :inbox_limits, only: [:create, :update, :destroy]
            end
          end
          resources :campaigns, only: [:index, :create, :show, :update, :destroy]
          resources :dashboard_apps, only: [:index, :show, :create, :update, :destroy]
          resource :jrc_broker, only: [:show, :update], controller: 'jrc_broker' do
            get :assignment_policy
            put :assignment_policy, action: :update_assignment_policy
            get :resources
            post :adopt
            get :onboarding, action: :onboardings
            post :onboarding, action: :create_onboarding
            get 'onboarding/:operation_id', action: :onboarding
            post 'onboarding/:operation_id/recover', action: :recover_onboarding
            get 'inboxes/:inbox_id/status', action: :status
            get 'inboxes/:inbox_id/summary', action: :connection_summary
            get 'inboxes/:inbox_id/history-sync', action: :history_sync
            post 'inboxes/:inbox_id/pair', action: :pair
            get 'inboxes/:inbox_id/pair-operations/:operation_id', action: :pair_operation
            post 'inboxes/:inbox_id/disconnect', action: :disconnect
            post 'inboxes/:inbox_id/confirm_identity', action: :confirm_identity
            get 'inboxes/:inbox_id/distribution', action: :connection_distribution
            put 'inboxes/:inbox_id/distribution', action: :update_connection_distribution
            get 'inboxes/:inbox_id/distribution-history', action: :connection_distribution_history
            get 'inboxes/:inbox_id/history', action: :connection_history
            patch 'inboxes/:inbox_id/configuration', action: :update_connection_configuration
            get 'inboxes/:inbox_id/grants', action: :grants
            put 'inboxes/:inbox_id/grants', action: :update_grants
            put 'inboxes/:inbox_id/agents', action: :assign_agents
          end
          namespace :channels do
            resource :twilio_channel, only: [:create]
          end
          resources :conversations, only: [:index, :create, :show, :update, :destroy] do
            collection do
              get :meta
              get :search
              get :unread_counts, to: 'conversations/unread_counts#index'
              post :filter
            end
            scope module: :conversations do
              resources :messages, only: [:index, :create, :destroy, :update] do
                member do
                  post :translate
                  post :retry
                end
              end
              resources :assignments, only: [:create]
              resources :labels, only: [:create, :index]
              resource :participants, only: [:show, :create, :update, :destroy]
              resource :direct_uploads, only: [:create]
              resource :draft_messages, only: [:show, :update, :destroy]
            end
            member do
              post :mute
              post :unmute
              post :transcript
              post :toggle_status
              post :toggle_priority
              post :toggle_typing_status
              post :update_last_seen
              post :unread
              post :custom_attributes
              get :attachments
              get :inbox_assistant
              get :reporting_events if ChatwootApp.enterprise?
            end
          end

          resources :search, only: [:index] do
            collection do
              get :conversations
              get :messages
              get :contacts
              get :articles
            end
          end

          namespace :customers do
            get :metadata, to: 'directory#metadata'
            get :identity, to: 'directory#identity'
            resources :operational_contacts, only: [:index]
            resources :economic_groups, only: [:index, :show, :create, :update, :destroy] do
              member do
                get :members
                get :history
                post :assign
              end
            end
            resources :taxonomies, only: [:index, :show, :create, :update, :destroy] do
              post :preview, on: :collection
              member do
                get :members
                get :overrides
                get :history
                post :set_override
                delete 'overrides/:override_id', action: :remove_override
              end
            end
            post 'imports/preview', to: 'imports#preview'
            post 'imports/apply', to: 'imports#apply'
            resources :import_runs, only: [:index, :show, :create] do
              collection do
                get :metadata
                get :template
              end
              member do
                post :preview
                post :apply
                get :rows
                get :errors
              end
            end
            resources :companies, only: [:index, :show, :create, :update, :destroy] do
              get :duplicates, on: :collection
              member do
                get :overview
                get :attendance
                get :relationships
                get :backoffice
                get :timeline
                get :records
              end
              resources :addresses, only: [:create, :update, :destroy]
            end
            resources :contacts, only: [:index, :show, :create, :update] do
              member do
                get :overview
                get :attendance
                get :records
                get :company_history
                get :duplicates
                get :timeline
                post :merge
              end
              resources :contact_points, only: [:create, :update, :destroy]
              resource :signing_identity, only: [:show, :update], controller: 'contact_signing_identities'
            end
          end

          resources :companies, only: [:index, :show, :create, :update, :destroy] do
            collection do
              get :search
            end
            member do
              post :destroy_custom_attributes
              delete :avatar
            end
            scope module: :companies do
              resources :contacts, only: [:index, :create, :destroy] do
                collection do
                  get :search
                end
              end
              resources :conversations, only: [:index]
              resources :notes, only: [:index]
            end
          end
          resources :contacts, only: [:index, :show, :update, :create, :destroy] do
            collection do
              get :active
              get :search
              post :filter
              post :import
              post :export
            end
            member do
              get :contactable_inboxes
              post :destroy_custom_attributes
              delete :avatar
            end
            scope module: :contacts do
              resources :conversations, only: [:index]
              resources :contact_inboxes, only: [:create]
              resources :labels, only: [:create, :index]
              resources :notes
              get :attachments, to: 'attachments#index'
              post :call, on: :member, to: 'calls#create' if ChatwootApp.enterprise?
            end
          end
          namespace :sales do
            resource :pipeline, only: :show, controller: :pipeline
            resource :summary, only: :show, controller: :summary
            resource :metadata, only: :show, controller: :metadata
            resources :opportunities, only: [:index, :show, :create, :update] do
              member do
                patch :move
                patch :archive
              end
              resources :activities, only: :create
            end
            resources :activities, only: :update
          end
          resources :jrc_flow_connections, only: [:index, :show, :create, :update] do
            member do
              post :verify
              post :install
              post :disconnect
            end
            resources :flows, controller: 'jrc_remote_flows' do
              get :metadata, on: :collection
              post :import_preview, on: :collection
              post :import_definition, on: :collection
              member do
                get :export_definition
                get :runs
                post :activate
                post :pause
                post :duplicate
                post :stop_run
                post :validate_definition
                post :simulate
              end
            end
          end
          post 'jrc_broker/inboxes/:inbox_id/live-ingress/v1/capability', to: 'jrc_broker_live_ingress#capability'
          post 'jrc_broker/inboxes/:inbox_id/live-ingress/v1/messages', to: 'jrc_broker_live_ingress#create'
          post 'jrc_broker/inboxes/:inbox_id/live-ingress/v1/receipts/:broker_message_id', to: 'jrc_broker_live_ingress#receipt'
          get 'jrc_history_import/inboxes/:inbox_id', to: 'jrc_history_imports#capability'
          get 'jrc_history_sync/v2/inboxes/:inbox_id', to: 'jrc_history_syncs#capability'
          post 'jrc_history_sync/v2/inboxes/:inbox_id/bootstrap', to: 'jrc_history_syncs#bootstrap'
          post 'jrc_history_sync/v2/inboxes/:inbox_id/messages', to: 'jrc_history_syncs#create'
          post 'jrc_history_sync/v2/inboxes/:inbox_id/media', to: 'jrc_history_syncs#media'
          get 'jrc_history_sync/v2/inboxes/:inbox_id/receipts/:receipt_id', to: 'jrc_history_syncs#receipt'
          post 'jrc_history_import/inboxes/:inbox_id/bootstrap', to: 'jrc_history_imports#bootstrap'
          post 'conversations/:conversation_id/jrc_history_import', to: 'jrc_history_imports#create'
          get 'jrc_flow_effects/capabilities', to: 'jrc_flow_effects#capabilities'
          get 'jrc_domain_commands/capabilities', to: 'jrc_domain_commands#capabilities'
          post 'conversations/:conversation_id/jrc_domain_commands', to: 'jrc_domain_commands#create'
          get 'conversations/:conversation_id/jrc_domain_commands/:operation_id', to: 'jrc_domain_commands#show'
          get 'conversations/:conversation_id/jrc_flow_effects/context', to: 'jrc_flow_effects#context'
          post 'conversations/:conversation_id/jrc_flow_effects', to: 'jrc_flow_effects#create'
          get 'conversations/:conversation_id/jrc_flow_effects/:operation_id', to: 'jrc_flow_effects#show'
          resources :jrc_flows do
            get :metadata, on: :collection
            post :import_preview, on: :collection
            post :import_definition, on: :collection
            member do
              get :export_definition
              post :activate
              post :pause
              post :duplicate
              post :stop_run
              post :validate_definition
              post :simulate
              post :start
              get :runs
            end
          end
          namespace :jrc_campaigns do
            resources :test_authorizations, only: [:index, :create, :destroy]
            resources :test_deliveries, only: [:index, :show]
            resources :consents, only: [:index, :create, :destroy] do
              collection do
                post :import_preview
                post :import_csv
              end
            end
            resource :metadata, only: :show, controller: :metadata do
              post :template_media
              post :sync_templates
            end
            resources :blacklists, only: [:index, :create, :destroy]
            resources :sanitized_lists, only: [:index, :show, :create, :destroy]
            resources :media_assets, only: :create
            resources :campaigns do
              collection do
                post :audience_preview
                get :analytics
                post :test_message
                post :validate_message
              end
              member do
                post :launch
                post :request_review
                post :approve
                post :pause
                post :resume
                post :cancel
                post :duplicate
                get :preview
                get :report
                get :export
              end
            end
          end
          namespace :relationship do
            get :retention, to: 'retention#show'
            get :local_role_options, to: 'local_role_options#index'
            resources :management_requests, only: [:index, :create] do
              post :route, on: :member
              get :resolution_options, on: :member
            end
            get 'retention/status', to: 'retention#status'
            post 'retention/start', to: 'retention#start'
            resources :portfolio_groups, only: [:index, :show, :create, :update] do
              post :customer_review, on: :member
              get :history, on: :member
              get :history_detail, on: :member
              get :export_history, on: :member
              get :workload, on: :member
              member do
                get :customers
                patch :customers, action: :update_customers, as: :update_customers
              end
            end
            resources :survey_models, only: [:index, :show, :create, :update] do
              collection { get :options }
              member do
                post :validate
                post :publish
                post :duplicate
                post :deactivate
                post :dispatch, action: :evaluate_dispatch
                get :history
              end
            end
            get :metadata, to: 'dashboard#metadata'
            get :dashboard, to: 'dashboard#show'
            get :drilldown, to: 'dashboard#drilldown'
            get :team, to: 'dashboard#team'
            get 'team/:analyst_id/withdrawal_readiness', to: 'dashboard#withdrawal_readiness'
            post 'team/:analyst_id/withdraw', to: 'dashboard#withdraw'
            post 'team/:analyst_id/restore', to: 'dashboard#restore'
            get 'team/:analyst_id/capacity', to: 'analyst_capacities#show'
            get 'team/:analyst_id/cadences', to: 'analyst_cadences#index'
            get 'team/:analyst_id/native_responsibilities', to: 'analyst_native_responsibilities#index'
            post 'team/:analyst_id/cadences/:id/cancel', to: 'analyst_cadences#cancel'
            resources :documents, only: [:index, :show, :create, :update] do
              member do
                get :responsibles
                get :history
                post :version
                get 'versions/:version_id/download', action: :download, as: :download
              end
            end
            resources :portfolio, only: [:index, :show, :create, :update] do
              member do
                post :recalculate
                post :activity
                get :recommendations
                get :channels
                get :work_context
                patch :transfer_lock
                get :product_health_history
                post :native_csat
                post :manual_attendance
              end
            end
            get 'records/:kind', to: 'records#index'
            get 'records/:kind/:id', to: 'records#show'
            post 'records/:kind', to: 'records#create'
            patch 'records/:kind/:id', to: 'records#update'
            post 'records/:kind/:id/opportunity', to: 'records#opportunity'
            post 'portfolio/batch', to: 'portfolio#batch'
            resources :reviewed_batches, only: [:index, :create, :show] do
              member do
                post :cancel_pending
                post :approve
                post :request_approval
                post :advance
                post :cancel
              end
            end
            resources :distribution_approval_origins, only: [:show]
            resources :cadences, only: [:show] do
              member do
                post :advance
                post :cancel
              end
            end
            post 'actions/batch', to: 'records#batch'
            post 'surveys/:id/deliver', to: 'records#deliver_survey'
            get 'surveys/:id/link', to: 'records#survey_link'
            get 'surveys/:id/voice_preview', to: 'records#voice_preview'
            post 'surveys/:id/voice_preview', to: 'records#voice_preview'
            patch 'surveys/:id/treatment', to: 'records#treat_survey'
            scope 'survey_administration/:kind', constraints: { kind: /definitions|rules/ } do
              get '/', to: 'survey_administration#index'
              post '/', to: 'survey_administration#save'
              patch '/:id', to: 'survey_administration#save'
              post '/:id/duplicate', to: 'survey_administration#duplicate'
              get '/:id/history', to: 'survey_administration#history'
            end
            post :survey_policy_preview, to: 'survey_administration#preview'
            get :survey_decisions, to: 'survey_administration#decisions'
            get :survey_origins, to: 'survey_administration#origins'
            get 'survey_responses/export', to: 'records#export_surveys'
            resources :handoffs, only: [:index, :create] do
              member do
                get :context
                post :decide
              end
            end
            get :export, to: 'dashboard#export'
            get :export_history, to: 'dashboard#export_history'
            resource :configuration, only: [:show, :update], controller: :configuration
            post 'configuration/restore', to: 'configuration#restore'
            post 'configuration/health_preview', to: 'health_configuration_previews#create'
            get :playbooks, to: 'configuration#playbooks'
            get 'playbooks/:id/history', to: 'configuration#playbook_history'
            get :playbook_options, to: 'configuration#playbook_options'
            post :playbook_preview, to: 'configuration#playbook_preview'
            get :playbook_executions, to: 'configuration#playbook_executions'
            post :playbooks, to: 'configuration#save_playbook'
            patch 'playbooks/:id', to: 'configuration#save_playbook'
            post 'playbooks/:id/restore', to: 'configuration#restore_playbook'
          end
          namespace :crm do
            resource :dashboard, only: :show, controller: :dashboards
            resource :funnel, only: :show, controller: :funnels
            resources :reports, only: :index
            resources :leads, only: [:index, :show, :create, :update, :destroy] do
              get :for_contact, on: :collection
              post :from_contact, on: :collection
              post :from_conversation, on: :collection
              member do
                post :convert
                post :lose
              end
            end
            resources :deals, only: [:index, :show, :create, :update] do
              resources :products, controller: :deal_products, only: [:index, :create, :update, :destroy]
              member do
                post :move_stage
                post :win
                post :lose
              end
            end
            resources :management, only: [:index]
            resource :organization_structure, only: [:show], controller: :organization_structure do
              patch :settings, action: :update_settings
              post :companies, action: :create_company
              patch 'companies/:company_id', action: :update_company
              post :business_units, action: :create_business_unit
              patch 'business_units/:business_unit_id', action: :update_business_unit
              delete 'business_units/:business_unit_id', action: :destroy_business_unit
              post :team_scopes, action: :create_team_scope
              patch 'team_scopes/:scope_id', action: :update_team_scope
              delete 'team_scopes/:scope_id', action: :destroy_team_scope
              post :user_scopes, action: :create_user_scope
              patch 'user_scopes/:scope_id', action: :update_user_scope
              delete 'user_scopes/:scope_id', action: :destroy_user_scope
            end
            resources :pipelines
            resources :stages do
              post :reorder, on: :collection
            end
            resources :activities do
              post :complete, on: :member
            end
            resources :follow_ups do
              post :complete, on: :member
            end
            resources :products do
              patch :toggle_active, on: :member
            end
            resources :proposals do
              get :creation_options, on: :collection
              resources :items, controller: :proposal_items, only: [:create, :update, :destroy]
              member do
                get :pdf
                post :send_proposal
                post :duplicate
                post :request_approval
                post :approve
                post :accept
                post :reject
                post :cancel
                post :convert_to_order
              end
            end
            resources :sales_orders, only: [:index, :show, :create, :update] do
              post :preview, on: :collection
              get :selection_options, on: :collection
              member do
                get :pdf
                post :attachments, action: :upload_attachments
                get 'attachments/:attachment_id', action: :download_attachment, as: :attachment
              end
            end
            resources :contracts, only: [:index, :show, :create, :update] do
              member do
                get :pdf
                get :history
                post :documents, action: :upload_documents
                get 'documents/:attachment_id', action: :download_document, as: :document
                get :signed_document, action: :download_signed_document
                post :prepare_signature
                post :send_for_signature
                post :register_manual_signature
                post :renew
                post :addendum
              end
            end
            resources :commissions, only: [:index, :create, :update] do
              get :summary, on: :collection
              get :history, on: :collection
            end
            resources :commission_programs, only: [:index, :show, :create, :update] do
              post :simulate, on: :collection
            end
            resources :backoffice_requirement_rules, only: [:index, :create, :update] do
              get :capabilities, on: :collection
              get :options, on: :collection
            end
            resources :backoffice_orders, only: [:index, :show] do
              get :pdf, on: :member
            end
            resources :backoffice_requests, only: [:index, :show, :create, :update] do
              get 'requirements', to: 'backoffice_requirements#index'
              get 'requirements/history', to: 'backoffice_requirements#history'
              post 'requirements/adopt', to: 'backoffice_requirements#adopt'
              post 'requirements/answer', to: 'backoffice_requirements#answer'
              get 'completion_report', to: 'backoffice_completion_reports#show'
              get 'completion_handoff', to: 'backoffice_completion_handoffs#show'
              get 'completion_package', to: 'backoffice_completion_packages#show'
              get 'completion_package/download', to: 'backoffice_completion_packages#download'
              get 'completion_dossiers', to: 'backoffice_completion_dossiers#show'
              post 'completion_dossiers', to: 'backoffice_completion_dossiers#create'
              get 'completion_dossiers/:dossier_id/download', to: 'backoffice_completion_dossiers#download'
              get 'contract', to: 'backoffice_contracts#show'
              get 'contract/templates', to: 'backoffice_contracts#templates'
              patch 'contract', to: 'backoffice_contracts#update'
              get 'contract_versions', to: 'backoffice_contract_versions#index'
              get 'contract_signers', to: 'backoffice_signers#index'
              post 'contract_signers', to: 'backoffice_signers#create'
              get 'contract_signers/contacts', to: 'backoffice_signers#contacts'
              get 'contract_authorities', to: 'backoffice_authorities#index'
              post 'contract_authorities', to: 'backoffice_authorities#create'
              get 'contract_authorities/:proposal_id', to: 'backoffice_authorities#show'
              get 'contract_authorities/:proposal_id/pdf', to: 'backoffice_authorities#contract_pdf'
              get 'contract_authorities/:proposal_id/documents/:document_version_id', to: 'backoffice_authorities#document'
              get 'contract_signatures', to: 'backoffice_signature_deliveries#index'
              get 'contract_signatures/preparation', to: 'backoffice_signature_deliveries#preparation'
              post 'contract_signatures', to: 'backoffice_signature_deliveries#create'
              post 'contract_signatures/:delivery_id/cancel_prepared', to: 'backoffice_signature_deliveries#cancel_prepared'
              get 'contract_signatures/:delivery_id/evidence', to: 'backoffice_signature_deliveries#evidence'
              post 'contract_signatures/:delivery_id/capture_evidence', to: 'backoffice_signature_deliveries#capture_evidence'
              post 'contract_signatures/:delivery_id/accept_evidence', to: 'backoffice_signature_deliveries#accept_evidence'
              get 'contract_signatures/:delivery_id/evidence/:kind/download', to: 'backoffice_signature_deliveries#evidence_document'
              get 'contract_signatures/:delivery_id', to: 'backoffice_signature_deliveries#show'
              post 'contract_versions', to: 'backoffice_contract_versions#create'
              get 'contract_versions/:version_id/pdf', to: 'backoffice_contract_versions#download'
              get 'contract_versions/:version_id/differences', to: 'backoffice_contract_versions#differences'
              get :summary, on: :collection
              get :order_options, on: :collection
              get :workspace, on: :collection
              get 'document_versions', to: 'backoffice_documents#index'
              post 'document_versions', to: 'backoffice_documents#create'
              get 'document_versions/:version_id', to: 'backoffice_documents#download'
              post 'document_versions/:version_id/decision', to: 'backoffice_documents#decide'
              post 'document_versions/:version_id/recheck', to: 'backoffice_documents#recheck'
              member do
                post :decide_order
                post :advance
                post :documents, action: :upload_documents
                get 'documents/:attachment_id', action: :download_document, as: :document
                post :document_status
                post :issues, action: :add_issue
                post :resolve_issue
                post :confirm_provisioning
                post :reopen
              end
            end
            resource :signature_integration, only: [:show, :update] do
              post :check
            end
            resources :operations_queues, only: [:index, :create, :update]
            resources :operations_sla_policies, only: [:index, :create, :update]
            resources :invoices, only: [:index, :show, :create, :update]
            resources :payments, only: [:index, :create]
            resources :contract_templates, only: [:index, :show, :create, :update, :destroy]
            resources :goals, only: [:index, :create, :update] do
              get :dashboard, on: :collection
            end
            resources :customers, only: [:show]
            resources :lost_reasons
            get 'lead_fields', to: 'settings#lead_fields'
            patch 'lead_fields', to: 'settings#update_lead_fields'
            resource :wallet, only: :show
            resources :timeline, only: :index
            get 'public/proposals/:token', to: 'public_proposals#show'
            post 'public/proposals/:token/view', to: 'public_proposals#record_view'
            post 'public/proposals/:token/accept', to: 'public_proposals#accept'
            post 'public/proposals/:token/reject', to: 'public_proposals#reject'
          end
          post 'jrc_copilot/ask', to: 'jrc_copilot#ask'
          namespace :jrc_nico do
            scope :helpdesk do
              get '/', to: 'helpdesk#show'
              get :events, to: 'helpdesk#events'
              get :approvals, to: 'helpdesk#approvals'
              get :catalog, to: 'helpdesk#catalog'
              get :report, to: 'helpdesk#report'
              get :reports, to: 'helpdesk#reports'
              get 'reports/:id', to: 'helpdesk#report_history'
              get :kpis, to: 'helpdesk#kpis'
              get :broker_health, to: 'helpdesk#broker_health'
              post :policies, to: 'helpdesk#create_policy'
              post 'policies/:id/publish', to: 'helpdesk#publish_policy'
              post 'policies/:id/disable', to: 'helpdesk#disable_policy'
              post :simulate, to: 'helpdesk#simulate'
              post :group_preview, to: 'helpdesk#group_preview'
              post :group_prepare, to: 'helpdesk#group_prepare'
              post :profile, to: 'helpdesk#profile'
              post :approvals, to: 'helpdesk#prepare_approval'
              post 'approvals/:id/approve', to: 'helpdesk#approve'
              post 'approvals/:id/cancel', to: 'helpdesk#cancel'
              post 'approvals/:id/reconcile', to: 'helpdesk#reconcile'
            end
            resource :operations, only: [:show], controller: :operations do
              get :notices
              post 'notices/:id/read', action: :read_notice
              post 'notices/:id/retry', action: :retry_notice
              get :conversations
              post :ask
              post :transcribe
              post :prepare
              post :takeover
              post 'commands/:id/confirm', action: :confirm
              post 'commands/:id/cancel', action: :cancel
              post 'commands/:id/claim', action: :claim
              post 'commands/:id/receipt', action: :receipt
            end
            resource :assistance, only: [:show], controller: :assistance do
              post :authorize
              post :dismiss
            end
            resource :erp, only: [:show, :update], controller: :erp do
              post :bind
              post :revoke
            end
            resources :agents, only: [:index]
            resources :proposals, only: [:create] do
              post :approve, on: :member
            end
            resources :knowledge_documents, only: [:index, :create, :update] do
              post :approve, on: :member
            end
            resources :runs, only: [:index, :show, :create] do
              post :cancel, on: :member
            end
          end
          get 'jrc_copilot/context', to: 'jrc_copilot#context'
          namespace :jrc_ai do
            get 'legacy_reservations', to: 'legacy_reservations#index'
            post 'legacy_reservations/:type/:id/simulate', to: 'legacy_reservations#simulate'
            post 'legacy_reservations/:type/:id/reconcile', to: 'legacy_reservations#reconcile'
            resource :cockpit, only: :show, controller: :cockpit
            resources :agents, only: :index
            resources :providers do
              post :model_catalogue, on: :collection
              post :validate_configuration, on: :member
              post :make_default, on: :member
              patch :speech_configuration, on: :member
            end
            get :usage, to: 'usage#index'
          end

          resources :jrc_migration_batches, only: [:index, :show, :create] do
            member do
              post :preview
              post :execute
              get :reconciliation
              post :accept
              get :errors
              get :events
              post 'items/:item_id/scan', action: :scan
              post 'items/:item_id/recover_media', action: :recover_media
            end
          end
          resources :data_imports, only: [:index, :show, :create] do
            collection do
              post :validate_source
            end
            member do
              post :start
              post :retry, action: :retry_import
              post :abandon
              get :error_logs
              get :skip_logs
              get :reconciliation
            end
          end
          resources :csat_survey_responses, only: [:index] do
            collection do
              get :metrics
              get :download
            end
            member do
              patch :update if ChatwootApp.enterprise?
            end
          end
          resources :applied_slas, only: [:index] do
            collection do
              get :metrics
              get :download
            end
          end
          resources :reporting_events, only: [:index] if ChatwootApp.enterprise?

          if ChatwootApp.enterprise?
            resources :calls, only: [:index]
            resource :whatsapp_calling_configuration, only: [:show]
            resources :whatsapp_calls, only: [:show] do
              member do
                post :accept
                post :reject
                post :terminate
                post :upload_recording
              end
              collection do
                post :initiate
                get :permission
                post :request_permission
              end
            end
          end

          resources :custom_attribute_definitions, only: [:index, :show, :create, :update, :destroy]
          resources :custom_filters, only: [:index, :show, :create, :update, :destroy]
          resource :branded_email_layout, only: [:show, :update]
          resources :inboxes, only: [:index, :show, :create, :update, :destroy] do
            get :assignable_agents, on: :member
            get :campaigns, on: :member
            get :agent_bot, on: :member
            post :set_agent_bot, on: :member
            delete :avatar, on: :member
            post :sync_templates, on: :member
            get :health, on: :member
            post :register_webhook, on: :member
            post :reset_secret, on: :member
            if ChatwootApp.enterprise?
              resource :conference, only: %i[create destroy], controller: 'conference' do
                get :token, on: :member
              end
              post :enable_whatsapp_calling, on: :member
              post :disable_whatsapp_calling, on: :member
              post :set_inbound_calls, on: :member
            end

            resource :csat_template, only: [:show, :create], controller: 'inbox_csat_templates' do
              post :analyze, on: :collection
            end
          end

          resources :inbox_members, only: [:create, :show], param: :inbox_id do
            collection do
              delete :destroy
              patch :update
            end
          end
          resources :labels, only: [:index, :show, :create, :update, :destroy]

          resources :notifications, only: [:index, :update, :destroy] do
            collection do
              post :read_all
              get :unread_count
              post :destroy_all
            end
            member do
              post :snooze
              post :unread
            end
          end
          resource :notification_settings, only: [:show, :update]

          resources :teams do
            resources :team_members, only: [:index, :create] do
              collection do
                delete :destroy
                patch :update
              end
            end
          end

          # Assignment V2 Routes
          resources :assignment_policies do
            resources :inboxes, only: [:index, :create, :destroy], module: :assignment_policies
          end

          resources :inboxes, only: [] do
            resource :assignment_policy, only: [:show, :create, :destroy], module: :inboxes
            resource :assignment_diagnostics, only: [:show], module: :inboxes
          end

          namespace :twitter do
            resource :authorization, only: [:create]
          end

          namespace :microsoft do
            resource :authorization, only: [:create]
          end

          namespace :google do
            resource :authorization, only: [:create]
          end

          namespace :instagram do
            resource :authorization, only: [:create]
          end

          namespace :tiktok do
            resource :authorization, only: [:create]
          end

          namespace :notion do
            resource :authorization, only: [:create]
          end

          namespace :whatsapp do
            resource :authorization, only: [:create]
          end

          resources :webhooks, only: [:index, :create, :update, :destroy]
          namespace :integrations do
            resources :apps, only: [:index, :show]
            resources :hooks, only: [:show, :create, :update, :destroy] do
              member do
                post :process_event
              end
            end
            resource :slack, only: [:create, :update, :destroy], controller: 'slack' do
              member do
                get :list_all_channels
              end
            end
            resource :dyte, controller: 'dyte', only: [] do
              collection do
                post :create_a_meeting
                post :add_participant_to_meeting
              end
            end
            resource :shopify, controller: 'shopify', only: [:destroy] do
              collection do
                post :auth
                get :orders
              end
            end
            resource :linear, controller: 'linear', only: [] do
              collection do
                delete :destroy
                get :teams
                get :team_entities
                post :create_issue
                post :link_issue
                post :unlink_issue
                get :search_issue
                get :linked_issues
              end
            end
            resource :notion, controller: 'notion', only: [] do
              collection do
                delete :destroy
              end
            end
          end
          resources :portals do
            member do
              patch :archive
              delete :logo
              post :send_instructions
              get :ssl_status
            end
            resources :categories do
              post :reorder, on: :collection
            end
            namespace :articles do
              resource :bulk_actions, only: [] do
                post :translate
                patch :update_status
                patch :update_category
                delete :delete_articles
              end
            end
            resources :articles do
              post :reorder, on: :collection
            end
          end

          resources :upload, only: [:create]
        end
      end
      # end of account scoped api routes
      # ----------------------------------

      namespace :integrations do
        resources :webhooks, only: [:create]
      end

      # Frontend API endpoint to trigger SAML authentication flow
      post 'auth/saml_login', to: 'auth#saml_login'

      resource :profile, only: [:show, :update] do
        delete :avatar, on: :collection
        member do
          post :availability
          post :auto_offline
          put :set_active_account
          post :resend_confirmation
          post :reset_access_token
        end

        # MFA routes
        scope module: 'profile' do
          resource :mfa, controller: 'mfa', only: [:show, :create, :destroy] do
            post :verify
            post :backup_codes
          end
          resources :sessions, only: [:index, :destroy]
        end
      end

      resource :notification_subscriptions, only: [:create, :destroy]

      namespace :widget do
        get 'service_desk/services', to: 'service_desk#services'
        get 'service_desk/services/:service_id/establishments', to: 'service_desk#establishments'
        get 'service_desk/knowledge', to: 'service_desk#knowledge'
        get 'service_desk/tickets', to: 'service_desk#index'
        post 'service_desk/tickets', to: 'service_desk#create'
        get 'service_desk/tickets/:id', to: 'service_desk#show'
        post 'service_desk/tickets/:id/replies', to: 'service_desk#reply'
        get 'service_desk/tickets/:id/notes/:note_id/attachments/:attachment_id', to: 'service_desk#attachment'
        get 'service_desk/tickets/:id/messages/:message_id/attachments/:attachment_id', to: 'service_desk#customer_attachment'
        resource :direct_uploads, only: [:create]
        resource :config, only: [:create]
        resources :campaigns, only: [:index]
        resources :events, only: [:create]
        get 'messages/:message_id/attachments/:attachment_id', to: 'messages#attachment'
        resources :messages, only: [:index, :create, :update]
        resources :conversations, only: [:index, :create] do
          collection do
            post :destroy_custom_attributes
            post :set_custom_attributes
            post :update_last_seen
            post :toggle_typing
            post :transcript
            get  :toggle_status
          end
        end
        resource :contact, only: [:show, :update] do
          collection do
            post :destroy_custom_attributes
            patch :set_user
          end
        end
        resources :inbox_members, only: [:index]
        resources :labels, only: [:create, :destroy]
        namespace :integrations do
          resource :dyte, controller: 'dyte', only: [] do
            collection do
              post :add_participant_to_meeting
            end
          end
        end
      end
    end

    namespace :v2 do
      resources :accounts, only: [:create] do
        scope module: :accounts do
          resources :summary_reports, only: [] do
            collection do
              get :agent
              get :team
              get :inbox
              get :label
              get :channel
            end
          end
          resources :reports, only: [:index] do
            collection do
              get :summary
              get :bot_summary
              get :agents
              get :inboxes
              get :labels
              get :teams
              get :conversations
              get :conversations_summary
              get :conversation_traffic
              get :drilldown
              get :bot_metrics
              get :inbox_label_matrix
              get :first_response_time_distribution
              get :outgoing_messages_count
              get :performance
            end
          end
          resource :year_in_review, only: [:show]
          resources :live_reports, only: [] do
            collection do
              get :conversation_metrics
              get :grouped_conversation_metrics
            end
          end
        end
      end
    end
  end

  if ChatwootApp.enterprise?
    namespace :enterprise, defaults: { format: 'json' } do
      namespace :api do
        namespace :v1 do
          resources :accounts do
            member do
              post :checkout
              post :subscription
              post :select_billing_currency
              get :limits
              post :toggle_deletion
              post :topup_checkout
              get :topup_options
            end
          end
        end
      end

      post 'webhooks/stripe', to: 'webhooks/stripe#process_payload'
      post 'webhooks/firecrawl', to: 'webhooks/firecrawl#process_payload'
    end
  end

  # ----------------------------------------------------------------------
  # Routes for platform APIs
  namespace :platform, defaults: { format: 'json' } do
    namespace :api do
      namespace :v1 do
        resources :users, only: [:create, :show, :update, :destroy] do
          member do
            get :login
            post :token
          end
        end
        resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
          delete :avatar, on: :member
        end
        resources :accounts, only: [:index, :create, :show, :update, :destroy] do
          resources :account_users, only: [:index, :create] do
            collection do
              delete :destroy
            end
          end
          resources :email_channel_migrations, only: [:create]
        end
      end
    end
  end

  # ----------------------------------------------------------------------
  # Routes for inbox APIs Exposed to contacts
  namespace :public, defaults: { format: 'json' } do
    namespace :api do
      namespace :v1 do
        resources :inboxes do
          scope module: :inboxes do
            resources :contacts, only: [:create, :show, :update] do
              resources :conversations, only: [:index, :create, :show] do
                member do
                  post :toggle_status
                  post :toggle_typing
                  post :update_last_seen
                end

                resources :messages, only: [:index, :create, :update]
              end
            end
          end
        end

        resources :csat_survey, only: [:show, :update]
      end
    end
  end

  get 'hc/:slug', to: 'public/api/v1/portals#show'
  get 'hc/:slug/sitemap.xml', to: 'public/api/v1/portals#sitemap'
  get 'hc/:slug/:locale', to: 'public/api/v1/portals#show', as: :public_portal_locale
  get 'hc/:slug/:locale/search', to: 'public/api/v1/portals/search#index', as: :portal_search
  get 'hc/:slug/:locale/articles', to: 'public/api/v1/portals/articles#index'
  get 'hc/:slug/:locale/categories', to: 'public/api/v1/portals/categories#index'
  get 'hc/:slug/:locale/categories/:category_slug', to: 'public/api/v1/portals/categories#show', as: :public_portal_category
  get 'hc/:slug/:locale/categories/:category_slug/articles', to: 'public/api/v1/portals/articles#index'
  get 'hc/:slug/articles/:article_slug.png', to: 'public/api/v1/portals/articles#tracking_pixel'
  get 'hc/:slug/articles/:article_slug.md', to: 'public/api/v1/portals/articles#show_markdown', as: :public_portal_article_markdown,
                                            defaults: { format: :md }
  get 'hc/:slug/articles/:article_slug', to: 'public/api/v1/portals/articles#show', as: :public_portal_article

  # ----------------------------------------------------------------------
  # Used in mailer templates
  resource :app, only: [:index] do
    resources :accounts do
      resources :conversations, only: [:show]
    end
  end

  # ----------------------------------------------------------------------
  # Routes for channel integrations
  mount Facebook::Messenger::Server, at: 'bot'
  get 'webhooks/twitter', to: 'api/v1/webhooks#twitter_crc'
  post 'webhooks/twitter', to: 'api/v1/webhooks#twitter_events'
  post 'webhooks/line/:line_channel_id', to: 'webhooks/line#process_payload'
  post 'webhooks/telegram/:bot_token', to: 'webhooks/telegram#process_payload'
  post 'webhooks/sms/:phone_number', to: 'webhooks/sms#process_payload'
  get 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#verify'
  post 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#process_payload'
  get 'webhooks/instagram', to: 'webhooks/instagram#verify'
  post 'webhooks/instagram', to: 'webhooks/instagram#events'
  post 'webhooks/tiktok', to: 'webhooks/tiktok#events'
  post 'webhooks/shopify', to: 'webhooks/shopify#events'
  post 'webhooks/docusign/:integration_id', to: 'webhooks/docusign#events'

  namespace :twitter do
    resource :callback, only: [:show]
  end

  namespace :linear do
    resource :callback, only: [:show]
  end

  namespace :shopify do
    resource :callback, only: [:show]
  end

  namespace :twilio do
    resources :callback, only: [:create]
    resources :delivery_status, only: [:create]

    if ChatwootApp.enterprise?
      post 'voice/call/:phone', to: 'voice#call_twiml', as: :voice_call
      post 'voice/status/:phone', to: 'voice#status', as: :voice_status
      post 'voice/conference_status/:phone', to: 'voice#conference_status', as: :voice_conference_status
      post 'voice/recording_status/:phone', to: 'voice#recording_status', as: :voice_recording_status
    end
  end

  get 'microsoft/callback', to: 'microsoft/callbacks#show'
  get 'google/callback', to: 'google/callbacks#show'
  get 'instagram/callback', to: 'instagram/callbacks#show'
  get 'tiktok/callback', to: 'tiktok/callbacks#show'
  get 'notion/callback', to: 'notion/callbacks#show'
  # ----------------------------------------------------------------------
  # Routes for external service verifications
  get '.well-known/assetlinks.json' => 'android_app#assetlinks'
  get '.well-known/apple-app-site-association' => 'apple_app#site_association'
  get '.well-known/microsoft-identity-association.json' => 'microsoft#identity_association'
  get '.well-known/cf-custom-hostname-challenge/:id', to: 'custom_domains#verify'

  # ----------------------------------------------------------------------
  # Internal Monitoring Routes
  require 'sidekiq/web'
  require 'sidekiq/cron/web'

  devise_for :super_admins, path: 'super_admin', controllers: { sessions: 'super_admin/devise/sessions' }
  devise_scope :super_admin do
    get 'super_admin/logout', to: 'super_admin/devise/sessions#destroy'
    namespace :super_admin do
      root to: 'dashboard#index'

      resource :app_config, only: [:show, :create]
      resource :push_diagnostics, only: [:show, :create] do
        post :destroy_subscriptions, on: :collection
      end

      # order of resources affect the order of sidebar navigation in super admin
      resources :accounts, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
        get 'service-desk-initialization', to: 'service_desk_initializations#show', as: :service_desk_initialization
        post 'service-desk-initialization', to: 'service_desk_initializations#create'
        get 'service-desk-initialization/receipts/:audit_id', to: 'service_desk_initializations#receipt', as: :service_desk_initialization_receipt
        post :seed, on: :member
        post :reset_cache, on: :member
        post :toggle_feature, on: :member
        get :impersonate, to: 'account_impersonations#show'
        get 'settings/inboxes', to: 'account_inboxes#index'
        get 'settings/inboxes/*path', to: 'account_inboxes#index'
        get 'settings', to: 'account_settings#show', defaults: { section: 'general' }
        get 'settings/:section', to: 'account_settings#show'
        post 'settings/:section/:resource', to: 'account_settings#create'
        patch 'settings/:section/:resource/:id', to: 'account_settings#update'
        delete 'settings/:section/:resource/:id', to: 'account_settings#destroy'
      end

      namespace :api, defaults: { format: 'json' } do
        resources :accounts, only: [] do
          resources :assignment_policies do
            resources :inboxes, only: [:index], module: :assignment_policies
          end

          resources :inboxes, only: [:index, :show, :create, :update, :destroy] do
            get :assignable_agents, on: :member
            resource :assignment_diagnostics, only: [:show], module: :inboxes
            get :campaigns, on: :member
            get :agent_bot, on: :member
            post :set_agent_bot, on: :member
            delete :avatar, on: :member
            post :sync_templates, on: :member
            get :health, on: :member
            post :register_webhook, on: :member
            post :reset_secret, on: :member

            resource :csat_template, only: [:show, :create], controller: 'inbox_csat_templates' do
              post :analyze, on: :collection
            end
            resource :assignment_policy, only: [:show, :create, :destroy], module: :inboxes
          end

          resources :inbox_members, only: [:create, :show], param: :inbox_id do
            collection do
              delete :destroy
              patch :update
            end
          end
          resources :agents, only: [:index]
          resources :teams, only: [:index]
          resources :labels, only: [:index]
          resources :portals, only: [:index]

          resources :callbacks, only: [] do
            collection do
              post :register_facebook_page
              get :register_facebook_page
              post :facebook_pages
              post :reauthorize_page
            end
          end

          namespace :channels do
            resource :twilio_channel, only: [:create]
          end

          namespace :twitter do
            resource :authorization, only: [:create]
          end

          namespace :microsoft do
            resource :authorization, only: [:create]
          end

          namespace :google do
            resource :authorization, only: [:create]
          end

          namespace :instagram do
            resource :authorization, only: [:create]
          end

          namespace :tiktok do
            resource :authorization, only: [:create]
          end

          namespace :whatsapp do
            resource :authorization, only: [:create]
          end
        end
      end
      resources :users, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
        delete :avatar, on: :member, action: :destroy_avatar
      end

      resources :access_tokens, only: [:index, :show]
      resources :installation_configs, only: [:index, :new, :create, :show, :edit, :update]
      resources :agent_bots, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
        delete :avatar, on: :member, action: :destroy_avatar
      end
      resources :platform_apps, only: [:index, :new, :create, :show, :edit, :update, :destroy]
      resources :platform_banners
      resource :instance_status, only: [:show]

      resource :settings, only: [:show] do
        get :refresh, on: :collection
      end
      resources :sip_credentials, only: [:index, :update, :destroy], param: :user_id
      resources :video_conference_settings, only: [:index, :update, :destroy], param: :user_id
      resources :bemtevi_integrations, only: :index do
        collection do
          patch :save_configuration
          post :test_connection
          post :synchronize
        end
      end
      resource :telephony_integration, only: :update do
        post :test_connection, on: :collection
      end
      resource :whatsapp_calling_configuration, only: %i[show update] do
        post :test_configuration, on: :collection
        post :enable_inbox_calling, on: :collection
        post :disable_inbox_calling, on: :collection
      end

      # resources that doesn't appear in primary navigation in super admin
      resources :account_users, only: [:new, :create, :show, :destroy]
    end
    authenticated :super_admin do
      mount Sidekiq::Web => '/monitoring/sidekiq'
    end
  end

  namespace :installation do
    get 'onboarding', to: 'onboarding#index'
    post 'onboarding', to: 'onboarding#create'
  end

  # ---------------------------------------------------------------------
  # JRC CRM public commercial proposals (no Chatwoot session required)
  get '/jrc/relacionamento/pesquisas/:token', to: 'relationship_surveys#show'
  post '/jrc/relacionamento/pesquisas/:token', to: 'relationship_surveys#update'
  get '/jrc/propostas/:account_id/:token', to: 'jrc_crm/public_proposals#show', as: :jrc_crm_public_proposal
  get '/jrc/propostas/:account_id/:token/pdf', to: 'jrc_crm/public_proposals#pdf', as: :jrc_crm_public_proposal_pdf
  post '/jrc/propostas/:account_id/:token/accept', to: 'jrc_crm/public_proposals#accept', as: :jrc_crm_public_proposal_accept
  post '/jrc/propostas/:account_id/:token/reject', to: 'jrc_crm/public_proposals#reject', as: :jrc_crm_public_proposal_reject

  # ---------------------------------------------------------------------
  # Routes for swagger docs
  get '/swagger/*path', to: 'swagger#respond'
  get '/swagger', to: 'swagger#respond'

  # ----------------------------------------------------------------------
  # Routes for testing
  resources :widget_tests, only: [:index] unless Rails.env.production?
end
