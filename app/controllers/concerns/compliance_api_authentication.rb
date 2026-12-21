# Accepts only Entra ID access tokens with the compliance API app role.
# Returns 401 for a missing or invalid token and 403 without the role. The
# bodies match CRUP's and don't say which check failed; the log does.
module ComplianceApiAuthentication
  extend ActiveSupport::Concern

  # Raised when a setting is missing. A deployment mistake rather than
  # something a retry fixes, so it surfaces as a 500 and goes to Sentry.
  class MissingConfiguration < StandardError; end

  MAX_REASON_LENGTH = 200
  MESSAGES = {
    bad_request: "Invalid request body", # for controllers refusing a body
    unauthorized: "Unauthorised",
    forbidden: "Forbidden",
    service_unavailable: "Access could not be checked"
  }.freeze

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

    # Bearer only, as CRUP accepts. The scheme is case-insensitive.
    token = request.authorization.to_s[/\ABearer (\S+)\z/i, 1]
    if token.nil?
      reason = request.authorization.present? ? "no Bearer token in Authorization header" : "no Authorization header"
      return refuse_compliance_request(:unauthorized, reason:)
    end

    claims = EntraId::AccessToken.decode(token, tenant_id:, audience:)
    # A roles claim that isn't a list is refused, as CRUP does.
    unless claims["roles"].is_a?(Array) && claims["roles"].include?(role)
      # These are logged after the signature check, so they're values Entra
      # signed. They show which app called and what role it was given.
      return refuse_compliance_request(:forbidden, reason: "missing role",
        oid: claims["oid"], azp: claims["azp"], roles: claims["roles"], expectedRole: role)
    end

    @compliance_caller_id = claims["oid"]
  rescue JWT::DecodeError => e
    refuse_compliance_request(:unauthorized, reason: e.message)
  rescue EntraId::SigningKeys::FetchError => e
    # Our fault, not the caller's, so tell the script to pause.
    Sentry.capture_exception(e)
    render_compliance_refusal(:service_unavailable)
  end

  # The reason can repeat values from the token, such as its kid. to_json
  # escapes control characters, so they can't add lines to the log, and the
  # cut stops long values making long lines.
  def refuse_compliance_request(status, reason:, **fields)
    details = {status: Rack::Utils.status_code(status), reason: reason.truncate(MAX_REASON_LENGTH), **fields}
    Rails.logger.info("Compliance API refused a request #{details.to_json}")
    render_compliance_refusal(status)
  end

  def render_compliance_refusal(status)
    render json: {message: MESSAGES.fetch(status)}, status:
  end
end
