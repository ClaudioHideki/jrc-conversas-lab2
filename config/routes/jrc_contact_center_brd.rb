# frozen_string_literal: true

resources :brd_operations, only: %i[index create]
post 'brd_operations/session', to: 'brd_operations#login'
delete 'brd_operations/session', to: 'brd_operations#disconnect'
