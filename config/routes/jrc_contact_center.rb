namespace :api, defaults: { format: 'json' } do
  namespace :v1 do
    resources :accounts, only: [] do
      namespace :jrc_contact_center, module: 'accounts/jrc_contact_center' do
        get 'context', to: 'context#show'
        get 'customer_context', to: 'customer_context#show'
        resource :agent_state, only: %i[show update], controller: 'agent_states'
        resource :acw_policy, only: %i[show update], controller: 'acw_policies'
        resources :qualifications, only: %i[index create update]
        get 'supervisor', to: 'supervisor#show'
        get 'pabx_monitor', to: 'pabx_monitor#show'
        get 'supervisor/extensions', to: 'supervisor#extensions'
        get 'supervisor/extensions/:member_id/history', to: '/api/v1/accounts/call_history#supervised'
        resources :commands, only: %i[index show create]
        resources :events, only: [:index] do
          post :reprocess, on: :member
        end
        resources :units, only: %i[index create update]
        resources :queues, only: %i[index create update]
        resources :queue_memberships, only: %i[index create update]
        resources :call_sessions, only: %i[index show] do
          patch :observations, on: :member
          get :observations, on: :member, to: 'call_observations#index'
        end
        resources :cases, only: %i[index show create update]
        resources :callbacks, only: %i[index create update]
        resources :routing_rules, only: %i[index create update]
        get 'reports/summary', to: 'reports#summary'
        get 'integrations/capabilities', to: 'integrations#capabilities'
        get 'integrations/health', to: 'integrations#health'
      end
    end
  end
end
