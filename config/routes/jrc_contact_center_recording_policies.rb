# frozen_string_literal: true

# Existing account and contact-center namespace supplied by the native parent draw.
resources :unit_recording_policy_drafts, only: %i[show update] do
  post :review, on: :member
  get :criteria, on: :member
end
