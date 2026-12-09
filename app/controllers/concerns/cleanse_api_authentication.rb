# Accepts only Entra ID access tokens with the cleanse app role. Returns 401
# for a missing or invalid token and 403 without the role, with no detail.
module CleanseApiAuthentication
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_cleanse_token
  end

  private

  # The token's azp claim: the identity that called, for logging.
  attr_reader :cleanse_caller_id

  def authenticate_cleanse_token
    config = Rails.application.config
    tenant_id, audience, role = config.cleanse_jwt_tenant_id, config.cleanse_jwt_audience, config.cleanse_jwt_role
    if [tenant_id, audience, role].any?(&:blank?)
      Rails.logger.error("Cleanse API refused a request: CLEANSE_JWT_* settings are missing")
      return head :service_unavailable
    end

    token, _options = ActionController::HttpAuthentication::Token.token_and_options(request)
    return head :unauthorized if token.blank?

    claims = EntraId::AccessToken.decode(token, tenant_id:, audience:)
    return head :forbidden unless Array(claims["roles"]).include?(role)

    @cleanse_caller_id = claims["azp"]
  rescue JWT::DecodeError
    head :unauthorized
  rescue EntraId::SigningKeys::FetchError => e
    # Our fault, not the caller's, so tell the script to pause.
    Sentry.capture_exception(e)
    head :service_unavailable
  end
end
