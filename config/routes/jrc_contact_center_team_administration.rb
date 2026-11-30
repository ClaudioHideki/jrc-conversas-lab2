resources :team_supervisions, only: %i[show update] do
  get :candidates, on: :member
end

resources :team_queue_links, only: %i[show update] do
  get :candidates, on: :member
end
