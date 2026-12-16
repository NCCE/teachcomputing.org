require "rails_helper"

RSpec.describe ComplianceApiAuthentication, type: :controller do
  controller(ActionController::API) do
    include ComplianceApiAuthentication

    def index
      render json: {caller: compliance_caller_id}
    end
  end

  before do
    stub_compliance_api_config
    stub_entra_signing_keys
  end

  def refusal_logged(**details)
    "Compliance API refused a request #{details.to_json}"
  end

  def call_with(token)
    request.headers["Authorization"] = "Bearer #{token}" if token
    get :index
  end

  it "accepts a valid token and exposes the caller's oid" do
    call_with(entra_token)

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["caller"]).to eq(EntraIdTokenHelpers::CALLER_ID)
  end

  it "accepts the Bearer scheme in any case" do
    request.headers["Authorization"] = "bearer #{entra_token}"
    get :index
    expect(response).to have_http_status(:ok)
  end

  it "fetches the signing keys once" do
    call_with(entra_token)

    expect(a_request(:get, entra_keys_url)).to have_been_made.once
  end

  describe "returns 401" do
    it "with no token, and logs that there was no header" do
      allow(Rails.logger).to receive(:info)
      call_with(nil)
      expect(response).to have_http_status(:unauthorized)
      expect(Rails.logger).to have_received(:info).with(refusal_logged(status: 401, reason: "no Authorization header"))
    end

    it "with a token that isn't a JWT, such as the achievements API secret" do
      call_with("not-a-jwt")
      expect(response).to have_http_status(:unauthorized)
    end

    it "with the Token scheme rather than Bearer" do
      request.headers["Authorization"] = "Token #{entra_token}"
      get :index
      expect(response).to have_http_status(:unauthorized)
    end

    it "with a non-Bearer authorization header, and logs that without the header's value" do
      allow(Rails.logger).to receive(:info)
      request.headers["Authorization"] = "Basic #{entra_token}"
      get :index
      expect(response).to have_http_status(:unauthorized)
      expect(Rails.logger).to have_received(:info)
        .with(refusal_logged(status: 401, reason: "no Bearer token in Authorization header"))
    end

    it "with an expired token" do
      call_with(entra_token(exp: 1.minute.ago.to_i))
      expect(response).to have_http_status(:unauthorized)
    end

    it "with a token that isn't valid yet" do
      call_with(entra_token(nbf: 10.minutes.from_now.to_i))
      expect(response).to have_http_status(:unauthorized)
    end

    it "with a token with no expiry" do
      call_with(entra_token(exp: nil))
      expect(response).to have_http_status(:unauthorized)
    end

    it "with a token with no oid" do
      call_with(entra_token(oid: nil))
      expect(response).to have_http_status(:unauthorized)
    end

    {"empty" => "", "not a string" => 123}.each do |description, oid|
      it "with a token whose oid is #{description}" do
        call_with(entra_token(oid:))
        expect(response).to have_http_status(:unauthorized)
      end
    end

    it "with a token signed by a key Entra doesn't publish" do
      other_key = JWT::JWK.new(OpenSSL::PKey::RSA.generate(2048), kid: entra_test_key[:kid])
      call_with(entra_token(key: other_key))
      expect(response).to have_http_status(:unauthorized)
    end

    it "with a token signed with HS256" do
      token = JWT.encode(entra_claims, entra_test_key.public_key.to_pem, "HS256", kid: entra_test_key[:kid])
      call_with(token)
      expect(response).to have_http_status(:unauthorized)
    end

    it "with an unsigned token (alg none)" do
      call_with(JWT.encode(entra_claims, nil, "none"))
      expect(response).to have_http_status(:unauthorized)
    end

    it "with the wrong issuer" do
      call_with(entra_token(iss: "https://login.microsoftonline.com/another-tenant/v2.0"))
      expect(response).to have_http_status(:unauthorized)
    end

    it "with the wrong audience" do
      call_with(entra_token(aud: "another-api"))
      expect(response).to have_http_status(:unauthorized)
    end

    it "with the wrong tenant" do
      call_with(entra_token(tid: "another-tenant"))
      expect(response).to have_http_status(:unauthorized)
    end

    {"a number" => "123", "an array" => "[]", "null" => "null"}.each do |description, header|
      it "with a token whose header is #{description}, without fetching keys" do
        allow(Rails.logger).to receive(:info)
        segments = [header, "{}", "x"].map { JWT::Base64.url_encode(_1) }
        call_with(segments.join("."))
        expect(response).to have_http_status(:unauthorized)
        expect(Rails.logger).to have_received(:info).with(refusal_logged(status: 401, reason: "Invalid header"))
        expect(a_request(:get, entra_keys_url)).not_to have_been_made
      end
    end

    it "without saying which check failed, but logs it" do
      allow(Rails.logger).to receive(:info)
      call_with(entra_token(exp: 1.minute.ago.to_i))
      expect(response.parsed_body).to eq("message" => "Unauthorised")
      expect(Rails.logger).to have_received(:info).with(refusal_logged(status: 401, reason: "Signature has expired"))
    end

    it "with the same body whichever check failed" do
      bodies = [nil, "not-a-jwt", entra_token(exp: 1.minute.ago.to_i), entra_token(aud: "another-api")].map do |token|
        call_with(token)
        [response.status, response.media_type, response.body]
      end
      expect(bodies.uniq).to eq([[401, "application/json", {message: "Unauthorised"}.to_json]])
    end

    it "without letting values from the token add lines to the log" do
      allow(Rails.logger).to receive(:info)
      call_with(JWT.encode(entra_claims, entra_test_key.signing_key, "RS256", kid: "unknown\nINFO forged line"))
      expect(response).to have_http_status(:unauthorized)
      expect(Rails.logger).to have_received(:info).with(a_string_including('unknown\\nINFO forged line'))
      expect(Rails.logger).not_to have_received(:info).with(a_string_including("\n"))
    end

    it "logging no more than 200 characters of the reason" do
      prefix = "Compliance API refused a request "
      lines = []
      allow(Rails.logger).to receive(:info) { |line| lines << line }
      call_with(JWT.encode(entra_claims, entra_test_key.signing_key, "RS256", kid: "k" * 500))

      reason = JSON.parse(lines.find { _1.to_s.start_with?(prefix) }.delete_prefix(prefix))["reason"]
      expect(reason.length).to eq(200)
      expect(reason).to start_with("Could not find public key for kid kkk").and end_with("...")
    end
  end

  describe "returns 403" do
    it "with a valid token without the compliance API role" do
      call_with(entra_token(roles: ["Another.Role"]))
      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body).to eq("message" => "Forbidden")
    end

    it "and logs who called, the roles they had and the role expected" do
      allow(Rails.logger).to receive(:info)
      call_with(entra_token(roles: ["Another.Role"]))
      expect(Rails.logger).to have_received(:info).with(refusal_logged(
        status: 403, reason: "missing role",
        oid: EntraIdTokenHelpers::CALLER_ID, azp: EntraIdTokenHelpers::CALLER_APP_ID,
        roles: ["Another.Role"], expectedRole: EntraIdTokenHelpers::ROLE
      ))
    end

    it "with a roles claim that is a string rather than a list" do
      call_with(entra_token(roles: EntraIdTokenHelpers::ROLE))
      expect(response).to have_http_status(:forbidden)
    end

    it "with a valid token with no roles" do
      call_with(entra_token(roles: nil))
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "raises, giving a 500" do
    {tenant_id: "COMPLIANCE_API_TENANT_ID", audience: "COMPLIANCE_API_CLIENT_ID", role: "COMPLIANCE_API_ROLE"}.each do |setting, env_var|
      it "when #{env_var} is blank, naming it" do
        stub_compliance_api_config(setting => "")
        expect { call_with(entra_token) }
          .to raise_error(ComplianceApiAuthentication::MissingConfiguration, "Compliance API settings missing: #{env_var}")
      end
    end
  end

  describe "returns 503" do
    it "when the signing keys can't be fetched, and reports it" do
      stub_request(:get, entra_keys_url).to_return(status: 500)
      allow(Sentry).to receive(:capture_exception)

      call_with(entra_token)

      expect(response).to have_http_status(:service_unavailable)
      expect(response.parsed_body).to eq("message" => "Access could not be checked")
      expect(Sentry).to have_received(:capture_exception).with(an_instance_of(EntraId::SigningKeys::FetchError))
    end

    it "when the keys response has no keys" do
      stub_request(:get, entra_keys_url).to_return(status: 200, body: {keys: []}.to_json)
      allow(Sentry).to receive(:capture_exception)

      call_with(entra_token)

      expect(response).to have_http_status(:service_unavailable)
    end
  end
end
