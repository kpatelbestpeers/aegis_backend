Rails.application.routes.draw do
  mount ActionCable.server => "/cable"

  namespace :api do
    namespace :v1 do
      # Proof-of-work challenge & Zero-Phone-Number Registration
      get  "auth/challenge", to: "auth#challenge"
      post "auth/register",  to: "auth#register"
      post "auth/login",     to: "auth#login"
      post "auth/logout",    to: "auth#logout"
      post "auth/verify",    to: "auth#verify"

      # Real-time Presence Status
      get  "presence",       to: "presence#index"

      # PreKey Bundle Management
      post "pre_keys",       to: "pre_keys#create"
      get  "pre_keys/:user_id", to: "pre_keys#show"

      # Ephemeral / Sealed-Sender Messages & History
      post "messages/send",    to: "messages#create"
      get  "messages/sync",    to: "messages#sync"
      get  "messages/history", to: "messages#history"
      post "messages/ack",     to: "messages#ack"

      # Contacts Sync
      resources :contacts, only: [:index, :create, :update, :destroy]

      # Media Uploads (Images & Videos)
      post "media",     to: "media#create"
      get  "media/:id", to: "media#show"

      # Groups & Invitations
      resources :groups, only: [:index, :create, :show, :update] do
        member do
          post :accept
          post :reject
          post :invite
        end
      end
      patch  "groups/:id/members/:user_id/role", to: "groups#update_role"
      delete "groups/:id/members/:user_id",      to: "groups#remove_member"

      # User Profile Management
      get   "profile",     to: "profiles#show"
      patch "profile",     to: "profiles#update"
      put   "profile",     to: "profiles#update"
      get   "users/:id/profile", to: "profiles#public_profile"

      # Coturn STUN/TURN Ephemeral Credentials
      get  "turn_credentials", to: "turn_credentials#show"

      # Client-Initiated Abuse Reporting
      post "abuse_reports",  to: "abuse_reports#create"
    end
  end

  # Healthcheck
  get "/up", to: proc { [200, { "Content-Type" => "application/json" }, [{ status: "ok", service: "aegis_backend" }.to_json]] }
end
