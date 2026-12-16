# Stands in for Entra ID in specs: a test key pair, the keys endpoint stubbed to
# serve its public half, and tokens signed with its private half.
module EntraIdTokenHelpers
  TENANT_ID = "11111111-1111-1111-1111-111111111111".freeze
  AUDIENCE = "22222222-2222-2222-2222-222222222222".freeze
  ROLE = "Cleanse.Anonymise".freeze
  CALLER_ID = "33333333-3333-3333-3333-333333333333".freeze
  CALLER_APP_ID = "44444444-4444-4444-4444-444444444444".freeze

  def entra_test_key
    @entra_test_key ||= JWT::JWK.new(OpenSSL::PKey::RSA.generate(2048), kid: "test-key")
  end

  def stub_compliance_api_config(tenant_id: TENANT_ID, audience: AUDIENCE, role: ROLE)
    allow(Rails.application.config).to receive_messages(
      compliance_api_tenant_id: tenant_id, compliance_api_client_id: audience, compliance_api_role: role
    )
  end

  def entra_keys_url
    "#{EntraId::AccessToken::AUTHORITY}/#{TENANT_ID}/discovery/v2.0/keys"
  end

  def stub_entra_signing_keys(*keys)
    keys = [entra_test_key] if keys.empty?
    stub_request(:get, entra_keys_url).to_return(status: 200, body: {keys: keys.map(&:export)}.to_json)
  end

  def entra_claims(**overrides)
    {
      iss: "#{EntraId::AccessToken::AUTHORITY}/#{TENANT_ID}/v2.0",
      aud: AUDIENCE,
      tid: TENANT_ID,
      roles: [ROLE],
      oid: CALLER_ID,
      azp: CALLER_APP_ID,
      nbf: Time.current.to_i,
      exp: 1.hour.from_now.to_i
    }.merge(overrides).compact
  end

  def entra_token(key: entra_test_key, **overrides)
    JWT.encode(entra_claims(**overrides), key.signing_key, "RS256", kid: key[:kid])
  end
end

RSpec.configure do |config|
  config.include EntraIdTokenHelpers
end
