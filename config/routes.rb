Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token

  namespace :admin do
    root to: "posts#index"
    resources :posts
    resources :comments, only: %i[index] do
      member do
        post :approve
        post :reject
      end
    end
    resource :settings, only: %i[show update] do
      post :test_email
    end
    resource :account, only: %i[show update]
    resource :export, only: %i[show]
    resources :themes, only: %i[index create destroy] do
      member do
        post :activate
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  # Theme-free diagnostics (plain text). Disabled unless MARMALADE_DIAGNOSTICS_TOKEN is set.
  get "/__marmalade/diagnostics", to: "diagnostics#show", as: :marmalade_diagnostics

  get "/theme-assets/*path", to: "theme_assets#show", as: :theme_asset, format: false
  get "/feed/entries", to: "feed/entries#index", as: :feed_entries
  get "/feed", to: "feeds#show", as: :feed, defaults: { format: :atom }
  get "/sitemap", to: "sitemaps#show", as: :sitemap, defaults: { format: :xml }
  get "/robots.txt", to: "robots#show", as: :robots
  get "/search", to: "searches#show", as: :search
  get "/random", to: "randoms#show", as: :random
  post "/newsletter", to: "newsletters#create", as: :newsletter
  get "/tags/:slug", to: "tags#show", as: :tag, constraints: { slug: /[a-z0-9]+(?:-[a-z0-9]+)*/ }

  root "home#index"


  # Comments before flat post URLs so /:slug/comments is not swallowed.
  get "/:slug/comments", to: "comments#index", as: :post_comments, constraints: { slug: /[a-z0-9]+(?:-[a-z0-9]+)*/ }
  post "/:slug/comments", to: "comments#create", constraints: { slug: /[a-z0-9]+(?:-[a-z0-9]+)*/ }

  # Flat post URLs last so reserved platform routes win.
  get "/:slug", to: "posts#show", as: :post, constraints: { slug: /[a-z0-9]+(?:-[a-z0-9]+)*/ }

  # Active Storage engine routes are appended after this file. A bare catch-all
  # would match /rails/active_storage/* first and 404 every blob (broken images
  # then show alt text — e.g. site title — in the public header).
  match "*path",
        to: "errors#not_found",
        via: :all,
        constraints: ->(req) { !req.path.start_with?("/rails/") }
end
