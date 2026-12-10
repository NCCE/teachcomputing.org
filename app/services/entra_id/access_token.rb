module EntraId
  # Checks an access token issued by Entra ID for a tenant and returns its
  # claims. Raises JWT::DecodeError if the token isn't valid.
  class AccessToken
    AUTHORITY = "https://login.microsoftonline.com".freeze

    def self.decode(token, tenant_id:, audience:)
      claims, _header = JWT.decode(token, nil, true,
        algorithms: ["RS256"], # rejects HS256 and unsigned (none) tokens
        jwks: SigningKeys.new(tenant_id),
        iss: "#{AUTHORITY}/#{tenant_id}/v2.0", verify_iss: true,
        aud: audience, verify_aud: true,
        required_claims: %w[exp]) # exp and nbf are checked when present

      raise JWT::InvalidPayload, "Invalid tenant" unless claims["tid"] == tenant_id

      claims
    end
  end
end
