module EntraId
  # Checks an access token issued by Entra ID for a tenant and returns its
  # claims. Raises JWT::DecodeError if the token isn't valid.
  class AccessToken
    AUTHORITY = "https://login.microsoftonline.com".freeze

    def self.decode(token, tenant_id:, audience:)
      raise JWT::DecodeError, "Invalid header" unless object_header?(token)

      claims, _header = JWT.decode(token, nil, true,
        algorithms: ["RS256"], # rejects HS256 and unsigned (none) tokens
        jwks: SigningKeys.new(tenant_id),
        iss: "#{AUTHORITY}/#{tenant_id}/v2.0", verify_iss: true,
        aud: audience, verify_aud: true,
        required_claims: %w[exp]) # nbf is checked when present

      raise JWT::InvalidPayload, "Invalid tenant" unless claims["tid"] == tenant_id
      # The caller's identity, so it must be a real value, as CRUP requires.
      raise JWT::InvalidPayload, "Missing or invalid oid" unless claims["oid"].is_a?(String) && claims["oid"].present?

      claims
    end

    # jwt 2.7.1 raises TypeError or NoMethodError, not DecodeError, when the
    # header is valid JSON but not an object, which would give a 500.
    def self.object_header?(token)
      JSON.parse(JWT::Base64.url_decode(token.split(".").first.to_s)).is_a?(Hash)
    rescue JSON::ParserError, ArgumentError
      true # not JSON at all: JWT.decode already raises DecodeError for this
    end
    private_class_method :object_header?
  end
end
