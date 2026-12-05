require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
# require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
# require "action_mailbox/engine"
# require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module TunnelbrawlApp
  class Application < Rails::Application
    # Initialize configuration defaults for Rails 8.0.
    config.load_defaults 8.0

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Only loads a smaller set of middleware suitable for API only apps.
    # Middleware like session, flash, cookies can be added back manually.
    # Skip views, helpers and assets when generating a new resource.

    # Adding back cookies and session middleware. Demo sessions ride on an
    # encrypted session cookie: HttpOnly, SameSite=Lax, Secure in production, and
    # no expiry date (the server ends the demo itself much sooner).
    config.session_store :cookie_store, key: "_tunnelbrawl_session",
      same_site: :lax, secure: Rails.env.production?, httponly: true
    config.middleware.use ActionDispatch::Cookies
    config.middleware.use ActionDispatch::Session::CookieStore, config.session_options

    # SameSite=Lax: browsers won't send the cookie on cross-site POST/PUT/DELETE,
    # which is what protects this cookie-authenticated API from CSRF.
    config.action_dispatch.cookies_same_site_protection = :lax

    # This is only a rails api
    config.api_only = true

  end
end
