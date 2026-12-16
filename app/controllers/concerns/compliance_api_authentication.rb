# Accepts only Entra ID access tokens with the compliance API app role.
# Returns 401 for a missing or invalid token and 403 without the role, with no
# detail.
module ComplianceApiAuthentication
  extend ActiveSupport::Concern

  # Raised when a setting is missing. A deployment mistake rather than
  # something a retry fixes, so it surfaces as a 500 and goes to Sentry.
  class MissingConfiguration < StandardError; end

  included do
    before_action :authenticate_compliance_token
  end

  private

  # The token's oid claim: the object ID of the identity that called, which
  # Microsoft recommends for identifying the caller. For logging.
  attr_reader :compliance_caller_id

  def authenticate_compliance_token
    config = Rails.application.config
    tenant_id, audience, role = config.compliance_api_tenant_id, config.compliance_api_client_id, config.compliance_api_role
    missing = {COMPLIANCE_API_TENANT_ID: tenant_id, COMPLIANCE_API_CLIENT_ID: audience, COMPLIANCE_API_ROLE: role}.select { _2.blank? }.keys
    raise MissingConfiguration, "Compliance API settings missing: #{missing.join(", ")}" if missing.any?

    token, _options = ActionController::HttpAuthentication::Token.token_and_options(request)
    return head :unauthorized if token.blank?

    claims = EntraId::AccessToken.decode(token, tenant_id:, audience:)
    return head :forbidden unless Array(claims["roles"]).include?(role)

    @compliance_caller_id = claims["oid"]
  rescue JWT::DecodeError => e
    # The message can repeat values from the token, such as its kid, so control
    # characters are replaced to stop a caller adding lines to the log.
    Rails.logger.info("Compliance API rejected a token: #{e.message.gsub(/[[:cntrl:]]/, " ")}")
    head :unauthorized
  rescue EntraId::SigningKeys::FetchError => e
    # Our fault, not the caller's, so tell the script to pause.
    Sentry.capture_exception(e)
    head :service_unavailable
  end
end
