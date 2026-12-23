require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_cable/engine"

Bundler.require(*Rails.groups)

module AegisBackend
  class Application < Rails::Application
    config.load_defaults 8.0

    # API-only mode
    config.api_only = true
    config.eager_load = false

    # Autoload lib and services
    config.autoload_paths << Rails.root.join("app/services")

    # ActionCable mount path
    config.action_cable.mount_path = "/cable"
    config.action_cable.disable_request_forgery_protection = true

    # Zero-metadata header sanitization: don't log sensitive cryptographic tokens
    config.filter_parameters += [:private_key, :signature, :encrypted_payload, :token]
  end
end
