# frozen_string_literal: true

Rails.application.routes.draw do
  resource :session, only: %i[new create destroy]
  resource :account, only: %i[edit update]
  resources :users, except: %i[show destroy]

  resources :issues, except: :destroy do
    resources :articles, only: %i[new create]
    resource :page_plan, only: %i[show update], path: 'seitenplan'
    resource :print_delivery, only: :show, path: 'druckerei'
    resource :draft, only: %i[show create], path: 'entwurf'
  end
  resources :articles, only: %i[show edit update destroy] do
    patch :move, on: :member
    resources :article_files, only: %i[new create], path: 'texte', path_names: { new: 'bearbeiten' }
    resources :images, only: :create, path: 'bilder'
    resources :article_images, only: :create, path: 'bildverwendungen'
    resource :preview, only: %i[show create], controller: 'article_previews', path: 'vorschau' do
      get 'seite-:page', action: :page, as: :page, constraints: { page: /\d+/ }, format: false
    end
  end
  resources :article_images, only: %i[update destroy], path: 'bildverwendungen' do
    patch :move, on: :member
  end
  resources :article_files, only: %i[show destroy], path: 'texte'
  resources :images, only: %i[show update destroy], path: 'bilder' do
    resources :image_versions, only: :create, path: 'versionen'
  end
  resources :image_versions, only: :show, path: 'bildversionen'

  mount MissionControl::Jobs::Engine, at: '/admin-jobs'

  get 'not_found', to: 'errors#not_found'
  get '404', to: 'errors#not_found'
  get 'unprocessable_entity', to: 'errors#unacceptable'
  get '422', to: 'errors#unacceptable'
  get 'internal_server_error', to: 'errors#internal_server_error'
  get '500', to: 'errors#internal_server_error'

  get 'up' => 'rails/health#show', as: :rails_health_check

  root 'issues#index'
end
