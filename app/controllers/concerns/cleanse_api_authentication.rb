# Accepts only Entra ID access tokens with the cleanse app role. Returns 401
# for a missing or invalid token and 403 without the role, with no detail.
module CleanseApiAuthentication
  extend ActiveSupport::Concern

  # Raised when a setting is missing. A deployment mistake rather than
  # something a retry fixes, so it surfaces as a 500 and goes to Sentry.
  class MissingConfiguration < StandardError; end

  included do
    before_action :authenticate_cleanse_token
  end

  private

  # The token's oid claim: the object ID of the identity that called, which
  # Microsoft recommends for identifying the caller. For logging.
  attr_reader :cleanse_caller_id

  def authenticate_cleanse_token
    config = Rails.application.config
    tenant_id, audience, role = config.cleanse_jwt_tenant_id, config.cleanse_jwt_audience, config.cleanse_jwt_role
    missing = {CLEANSE_JWT_TENANT_ID: tenant_id, CLEANSE_JWT_AUDIENCE: audience, CLEANSE_JWT_ROLE: role}.select { _2.blank? }.keys
    raise MissingConfiguration, "Cleanse API settings missing: #{missing.join(", ")}" if missing.any?

    token, _options = ActionController::HttpAuthentication::Token.token_and_options(request)
    return head :unauthorized if token.blank?

    claims = EntraId::AccessToken.decode(token, tenant_id:, audience:)
    return head :forbidden unless Array(claims["roles"]).include?(role)

    @cleanse_caller_id = claims["oid"]
  rescue JWT::DecodeError => e
    # The message can repeat values from the token, such as its kid, so control
    # characters are replaced to stop a caller adding lines to the log.
    Rails.logger.info("Cleanse API rejected a token: #{e.message.gsub(/[[:cntrl:]]/, " ")}")
    head :unauthorized
  rescue EntraId::SigningKeys::FetchError => e
    # Our fault, not the caller's, so tell the script to pause.
    Sentry.capture_exception(e)
    head :service_unavailable
  end
end
