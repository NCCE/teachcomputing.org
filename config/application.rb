require_relative "boot"

require "logger"
require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module TeachComputing
  class Application < Rails::Application
    config.action_dispatch.cookies_same_site_protection = :lax

    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Keep Rails UJS remote form behavior until Phase 3 (importmap/turbo migration).
    config.action_view.form_with_generates_remote_forms = true

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks generators])

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration can go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded after loading
    # the framework and any gems in your application.

    config.exceptions_app = routes

    config.generators do |g|
      g.orm :active_record, primary_key_type: :uuid
    end

    config.view_component.default_preview_layout = "view_component_preview"

    config.i18n.load_path += Dir[Rails.root.join("config", "locales", "**/*.{rb,yml}").to_s]

    config.mylearning_dashboard_url = ENV["MYLEARNING_DASHBOARD_URL"]

    config.static_asset_url = ENV["STATIC_FILE_PATH"]

    # CMS settings
    config.cms_provider = ENV["CMS_PROVIDER"]
    config.strapi_api_key = ENV["STRAPI_API_KEY"]
    config.strapi_api_url = ENV["STRAPI_API_URL"]
    config.strapi_graphql_url = ENV["STRAPI_GRAPHQL_URL"]
    config.strapi_connection_type = ENV["STRAPI_CONNECTION_TYPE"]

    # Auth Settings
    config.bypass_oauth = ENV["BYPASS_OAUTH"] == "true"
    config.stem_account_site = ENV["STEM_ACCOUNT_SITE"]
    config.stem_credentials_access_token = ENV["STEM_CREDENTIALS_ACCESS_TOKEN_KEY"]
    config.stem_credentials_refresh_token = ENV["STEM_CREDENTIALS_REFRESH_TOKEN_KEY"]

    config.stem_cpd_store_url = ENV["STEM_CPD_STORE_URL"]

    # Entra ID access tokens accepted by the compliance API. None are secret.
    config.compliance_api_tenant_id = ENV["COMPLIANCE_API_TENANT_ID"]
    config.compliance_api_client_id = ENV["COMPLIANCE_API_CLIENT_ID"] # the audience tokens must be issued for
    config.compliance_api_role = ENV["COMPLIANCE_API_ROLE"]
    # Turns the compliance API on. Unless this is "true", every request gets a 503.
    config.compliance_api_enabled = ENV["COMPLIANCE_API_ENABLED"] == "true"

    # default is true
    config.secure_cookies = ENV["SECURE_COOKIES"] != "off"
  end
end
