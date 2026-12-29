namespace :api, defaults: { format: 'json' } do
  namespace :v1 do
    resources :accounts, only: [] do
      namespace :jrc_contact_center, module: 'accounts/jrc_contact_center' do
        resources :agent_profiles, only: %i[index create update]
        resources :administration, only: %i[index show]
        get 'context', to: 'context#show'
        get 'customer_context', to: 'customer_context#show'
        resource :agent_state, only: %i[show update], controller: 'agent_states'
        draw :jrc_contact_center_acw
        resources :qualifications, only: %i[index create update]
        get 'supervisor', to: 'supervisor#show'
        resources :brd_operations, only: %i[index create]
        get 'pabx_monitor', to: 'pabx_monitor#show'
        get 'pabx_catalog/:id', to: 'pabx_catalog#show'
        get 'pabx_catalog/:id/local', to: 'pabx_catalog#local'
        get 'pabx_catalog/:id/review', to: 'pabx_catalog#review'
        post 'pabx_catalog/:id/sync', to: 'pabx_catalog#sync'
        get 'pabx_publications/:resource', to: 'pabx_publications#options'
        post 'pabx_publications/extensions/access', to: 'pabx_publications#access', defaults: { resource: 'extensions' }
        post 'pabx_publications/:resource/review', to: 'pabx_publications#review'
        post 'pabx_publications/:resource/publish', to: 'pabx_publications#publish'
        post 'pabx_publications/:resource/check', to: 'pabx_publications#check'
        post 'pabx_catalog/queues', to: 'pabx_catalog#create'
        get 'supervisor/extensions', to: 'supervisor#extensions'
        get 'supervisor/extensions/:member_id/history', to: '/api/v1/accounts/call_history#supervised'
        resources :commands, only: %i[index show create]
        resources :events, only: [:index] do
          post :reprocess, on: :member
        end
        resources :units, only: %i[index show create update]
        resources :queues, only: %i[index show create update]
        resources :queue_memberships, only: %i[index show create update]
        resources :call_sessions, only: %i[index show] do
          patch :observations, on: :member
          get :observations, on: :member, to: 'call_observations#index'
        end
        resources :cases, only: %i[index show create update]
        resources :callbacks, only: %i[index create update]
        resources :routing_rules, only: %i[index show create update]
        get 'reports/summary', to: 'reports#summary'
        get 'integrations/capabilities', to: 'integrations#capabilities'
        get 'integrations/health', to: 'integrations#health'
      end
    end
  end
end

# Separate additive scope preserves the existing operational routes unchanged.
namespace :api, defaults: { format: 'json' } do
  namespace :v1 do
    resources :accounts, only: [] do
      namespace :jrc_contact_center, module: 'accounts/jrc_contact_center' do
        resource :pause_catalog, only: %i[show update], controller: 'pause_catalogs'
        resources :qualifications, only: [] do
          patch :draft, on: :member
          post :confirm_reason, on: :member
          get :form_context, on: :member
        end
        resources :access_authorizations, path: 'access_authorizations/:subject_type', only: %i[index show update]
        draw :jrc_contact_center_team_administration
        resources :ivr_drafts, only: %i[index show create update] do
          post :brd_plan, on: :member
          post :local_restoration, on: :member
          post :preview, on: :collection
          get :versions, on: :member
          get 'versions/:revision', on: :member, action: :version, as: :version
          get :export, on: :member
          post :simulate, on: :member
        end
        resources :acw_forms, only: %i[index show create update] do
          get :versions, on: :member
          get 'versions/:revision', on: :member, action: :version, as: :version
        end
        resources :configuration_audits, only: %i[index show] do
          get :export, on: :collection
          resource :configuration_review, only: %i[show create], controller: :configuration_reviews
        end
      end
    end
  end
end

# Additive operational history and institutional organization; established routes remain unchanged.
namespace :api, defaults: { format: 'json' } do
  namespace :v1 do
    resources :accounts, only: [] do
      namespace :jrc_contact_center, module: 'accounts/jrc_contact_center' do
        draw :jrc_contact_center_recording_policies
        resources :agent_state_histories, only: [:index]
        resources :audio_asset_moves, only: [:create]
        resources :audio_archives, only: [:create]
        resources :recording_archives, only: [:create]
        resources :audio_folders, only: %i[index show create update]
        resources :unit_calendars, only: %i[index show create update] do
          get :ivr_usages, on: :member
          get :preview, on: :member
        end
        resources :queue_calendars, only: %i[index show update destroy]
        get 'audio_synthesis/configuration', to: 'audio_synthesis#configuration'
        resources :audio_synthesis, param: :institutional_speech_key, only: %i[create show destroy] do
          get :preview, on: :member
          post :save, on: :member
        end
        resources :audio_assets, only: %i[index show create update] do
          post :duplicate, on: :member
          resource :usages, only: [:show], controller: 'audio_usages'
          resources :versions, only: %i[index show create], controller: 'audio_versions' do
            resource :bytes, only: [:show], controller: 'audio_bytes'
            resources :inspections, only: %i[index create], controller: 'audio_inspections'
          end
        end
      end
    end
  end
end

# Bounded additive recording and canonical pause routes; no URL, controller or authority change.
namespace :api, defaults: { format: 'json' } do
  namespace :v1 do
    resources :accounts, only: [] do
      namespace :jrc_contact_center, module: 'accounts/jrc_contact_center' do
        get 'reports/recordings/export', to: 'reports#recordings_export'
        get 'recordings/attendants', to: 'recording_attendants#index'
        resources :recordings, only: %i[index show] do
          get :quality_report, on: :collection, to: 'recording_quality_reports#index'
          get :playback, :download, on: :member
          post :reproduce, on: :member
          resource :quality_review, only: %i[show create], controller: 'quality_reviews' do
            get :history
            get :transcript
          end
          resource :ending_context, only: [:show], controller: 'recording_ending_contexts'
          resource :action_timeline, only: [:show], controller: 'recording_action_timelines'
          resource :internal_share, only: [:create], controller: 'recording_internal_shares'
          resources :tasks, only: %i[index create], controller: 'recording_tasks'
          resources :relationship_activities, only: %i[index create], controller: 'recording_relationship_activities'
          resource :ticket_intake, only: [:show], controller: 'recording_ticket_intakes'
          resource :customer_link, only: %i[show create], controller: 'recording_customer_links'
          resources :tickets, only: [:index], controller: 'recording_tickets'
          get :access_history, on: :member
        end
        resource :deferred_pause_request, only: %i[create destroy], controller: 'deferred_pause_requests' do
          post :preview
          post :apply
        end
      end
    end
  end
end

# Reviewed local audio intent; independent from provider publication.
namespace :api, defaults: { format: 'json' } do
  namespace :v1 do
    resources :accounts, only: [] do
      namespace :jrc_contact_center, module: 'accounts/jrc_contact_center' do
        resources :audio_catalog_retirements, only: [:create]
        resources :queue_audio_bindings, only: %i[show update]
        resources :audio_assets, only: [] do
          resource :catalog_retirement, only: [:create], controller: 'audio_catalog_retirements'
          resource :queue_usages, only: [:show], controller: 'audio_queue_usages'
        end
      end
    end
  end
end
