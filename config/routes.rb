Rails.application.routes.draw do
  # En config/routes.rb, al principio:
get '/export_data', to: proc { |env|
begin
  # Intentamos sacar los álbumes. 
  # Si la app en Render tiene acceso a la DB de Heroku, esto los mostrará.
  data = Album.all.as_json(include: [:artist, :genre]) 
  [200, { 'Content-Type' => 'application/json' }, [JSON.pretty_generate(data)]]
rescue => e
  [500, { 'Content-Type' => 'text/plain' }, ["Error: #{e.message}"]]
end
}
  get 'series_collection/index'
  
  # Endpoints para exportar datos (antes de devise para evitar problemas de autenticación)
  get 'data_export/check', to: 'data_export#check_data'
  get 'data_export/all', to: 'data_export#export_all'
  # Rutas cortas para facilitar acceso
  get 'check', to: 'data_export#check_data'
  get 'export', to: 'data_export#export_all'
  
  devise_for :users, controllers: { omniauth_callbacks: 'users/omniauth_callbacks' }
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Defines the root path route ("/")
  # root "posts#index"

  root to: 'home#index'
  
  # Mosaic navigation routes
  get 'music', to: 'music#genres_mosaic'  # Genre selection mosaic
  get 'music/genres/:genre_id', to: 'music#authors_mosaic', as: 'music_genre'
  get 'music/genres/:genre_id/albums', to: 'music#genre_albums_mosaic', as: 'music_genre_albums'
  get 'music/authors/:author_id', to: 'music#albums_mosaic', as: 'music_author'
  
  get 'series_collection', to: 'series_collection#index' # Series collection home
  resources :series

  resources :genres
  resources :authors
  resources :albums do
    collection do
      get 'search_info'
    end
    member do
      # Saca/devuelve el álbum a las sugerencias de Get Lucky sin borrarlo.
      patch 'dismiss'
      patch 'restore'
    end
  end
  resources :countries

  # Get Lucky functionality - direct access to random recommendations
  get 'get_lucky', to: 'home#get_lucky'

  namespace :api do
    get 'musicbrainz/search'
    get 'musicbrainz/release/:id', to: 'musicbrainz#release'
    get 'musicbrainz/cover/:id', to: 'musicbrainz#cover'
    get 'imdb/search'
    get 'imdb/details/:id', to: 'imdb#details'
    get 'imdb/poster/:id', to: 'imdb#poster'
    get 'imdb/poster_proxy', to: 'imdb#poster_proxy'
    get 'authors', to: 'authors#index'
    get 'recommendations/by_genre/random', to: 'recommendations#by_genre', defaults: { id: 'random' }
    get 'recommendations/by_genre/:id', to: 'recommendations#by_genre'
    resources :albums, only: [] do
      post 'rate', to: 'ratings#create'
    end
  end

  get 'statistics', to: 'statistics#index'
end
