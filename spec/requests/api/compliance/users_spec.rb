require "rails_helper"

RSpec.describe "POST /api/compliance/users/anonymise" do
  let(:user) { create(:user) }
  let(:run_id) { "tranche1-2026-12-12-run01" }
  let(:token) { entra_token }

  before do
    stub_compliance_api_config
    stub_entra_signing_keys
    allow(Rails.application.config).to receive(:compliance_api_enabled).and_return(true)
  end

  def post_anonymise(body, token: self.token, headers: {})
    headers = headers.merge("CONTENT_TYPE" => "application/json")
    headers["Authorization"] = "Bearer #{token}" if token
    post "/api/compliance/users/anonymise", params: body.is_a?(String) ? body : body.to_json, headers:
  end

  def response_json
    response.parsed_body
  end

  describe "processing" do
    it "anonymises a matching user" do
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})

      expect(response).to have_http_status(:ok)
      expect(response_json).to include(
        "runId" => run_id,
        "dynamicsId" => user.stem_achiever_contact_no,
        "tcUserId" => user.id,
        "status" => "anonymised",
        "reason" => nil
      )
      expect(user.reload).to have_attributes(anonymised_reason: "retention_cleanse", first_name: User::ANONYMISED_MARKER)
    end

    it "returns exactly the response keys" do
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})

      expect(response_json.keys).to contain_exactly(
        "requestId", "runId", "startedAt", "finishedAt", "dynamicsId", "tcUserId", "status", "reason"
      )
    end

    it "returns a UUID request ID and UTC ISO 8601 times" do
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})

      utc_iso8601 = /\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z\z/
      expect(response_json["requestId"]).to match(Cleanse::AnonymiseContact::UUID)
      expect(response_json["startedAt"]).to match(utc_iso8601)
      expect(response_json["finishedAt"]).to match(utc_iso8601)
      expect(Time.iso8601(response_json["finishedAt"])).to be >= Time.iso8601(response_json["startedAt"])
    end

    it "returns already_anonymised and changes nothing on a re-run" do
      user.anonymise!(reason: :retention_cleanse)

      expect {
        post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})
      }.not_to(change { user.reload.anonymised_at })
      expect(response_json["status"]).to eq("already_anonymised")
    end

    it "matches regardless of case and surrounding spaces, and repeats the ID as sent" do
      sent = "  #{user.stem_achiever_contact_no.upcase} "
      post_anonymise({runId: run_id, dynamicsId: sent})

      expect(response_json).to include("status" => "anonymised", "dynamicsId" => sent)
    end

    it "returns not_found for an unknown contact" do
      post_anonymise({runId: run_id, dynamicsId: SecureRandom.uuid})

      expect(response_json).to include("status" => "not_found", "tcUserId" => nil)
    end

    it "returns not_found for an ID that isn't a UUID" do
      post_anonymise({runId: run_id, dynamicsId: "not-a-uuid"})

      expect(response_json["status"]).to eq("not_found")
    end

    it "returns error with a fixed reason when anonymising fails" do
      allow_any_instance_of(User).to receive(:anonymise!)
        .and_raise(ActiveRecord::StatementInvalid, "PG::Error: value #{user.email}")
      allow(Sentry).to receive(:capture_message)

      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})

      expect(response_json).to include("status" => "error", "reason" => Cleanse::AnonymiseContact::ERROR_REASON)
      expect(response.body).not_to include(user.email)
      expect(Sentry).to have_received(:capture_message)
        .with("Cleanse anonymise failed: ActiveRecord::StatementInvalid", extra: {tc_user_id: user.id})
    end

    it "changes nothing when anonymising fails, and anonymises the user on a re-run" do
      allow_any_instance_of(User).to receive(:anonymise!).and_raise(ActiveRecord::StatementInvalid)
      allow(Sentry).to receive(:capture_message)
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})
      expect(user.reload.anonymised_at).to be_nil

      allow_any_instance_of(User).to receive(:anonymise!).and_call_original
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})

      expect(response_json["status"]).to eq("anonymised")
      expect(user.reload.anonymised_at).to be_present
    end

    it "doesn't report not_found or already_anonymised to Sentry" do
      allow(Sentry).to receive(:capture_message)
      allow(Sentry).to receive(:capture_exception)
      user.anonymise!(reason: :retention_cleanse)

      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})
      post_anonymise({runId: run_id, dynamicsId: SecureRandom.uuid})

      expect(Sentry).not_to have_received(:capture_message)
      expect(Sentry).not_to have_received(:capture_exception)
    end

    it "returns error when looking up the contact fails" do
      allow(User).to receive(:find_by).and_raise(ActiveRecord::ConnectionTimeoutError)
      allow(Sentry).to receive(:capture_message)

      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})

      expect(response_json).to include("status" => "error", "tcUserId" => nil, "reason" => Cleanse::AnonymiseContact::ERROR_REASON)
      expect(Sentry).to have_received(:capture_message)
        .with("Cleanse anonymise failed: ActiveRecord::ConnectionTimeoutError", extra: {tc_user_id: nil})
    end
  end

  describe "logging" do
    let(:logged) { [] }

    before do
      allow(Rails.logger).to receive(:info).and_wrap_original do |original, *args, &block|
        logged.concat(args.grep(String))
        original.call(*args, &block)
      end
    end

    def anonymise_log_fields
      lines = logged.grep(/\ACompliance API anonymise /)
      expect(lines.size).to eq(1)
      JSON.parse(lines.first.delete_prefix("Compliance API anonymise "))
    end

    it "logs one line with the outcome and the caller" do
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no}, headers: {"CF-Connecting-IP" => "203.0.113.7"})

      expect(anonymise_log_fields).to include(
        "requestId" => response_json["requestId"],
        "runId" => run_id,
        "dynamicsId" => user.stem_achiever_contact_no,
        "tcUserId" => user.id,
        "status" => "anonymised",
        "startedAt" => response_json["startedAt"],
        "finishedAt" => response_json["finishedAt"],
        "durationMs" => an_instance_of(Integer),
        "callerIp" => "203.0.113.7",
        "callerOid" => EntraIdTokenHelpers::CALLER_ID
      )
    end

    {
      "isn't JSON" => ["not json", "body isn't valid JSON, or has a duplicated key"],
      "has a duplicated key" => [%({"runId":"r","dynamicsId":"a","dynamicsId":"b"}), "body isn't valid JSON, or has a duplicated key"],
      "isn't an object" => ["[]", "body isn't a JSON object"],
      "has an extra key" => [{runId: "r", dynamicsId: "a", other: "b"}, "keys aren't exactly runId and dynamicsId"],
      "has an empty value" => [{runId: "r", dynamicsId: ""}, "values aren't all non-empty strings"]
    }.each do |description, (body, reason)|
      it "logs why it refused a body that #{description}, without the body" do
        post_anonymise(body)

        expect(response).to have_http_status(:bad_request)
        expect(logged).to include(
          "Compliance API refused a request #{{status: 400, reason:, oid: EntraIdTokenHelpers::CALLER_ID}.to_json}"
        )
        expect(logged.grep(/refused/).join).not_to include('"r"', '"a"', "not json")
      end
    end

    it "logs no personal data" do
      personal_data = [user.first_name, user.last_name, user.email]

      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})

      expect(logged.join("\n")).not_to include(*personal_data)
    end

    it "logs the error status without the exception message" do
      allow_any_instance_of(User).to receive(:anonymise!)
        .and_raise(ActiveRecord::StatementInvalid, "PG::Error: value #{user.email}")
      allow(Sentry).to receive(:capture_message)

      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no})

      expect(anonymise_log_fields["status"]).to eq("error")
      expect(logged.join("\n")).not_to include(user.email)
    end
  end

  describe "refused requests" do
    it "returns 400 when a key is missing" do
      post_anonymise({runId: run_id})
      expect(response).to have_http_status(:bad_request)
      expect(response_json).to eq("message" => "Invalid request body")
    end

    it "returns 400 for an extra key" do
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no, other: "x"})
      expect(response).to have_http_status(:bad_request)
    end

    it "returns 400 for a value that isn't a non-empty string" do
      post_anonymise({runId: 1, dynamicsId: user.stem_achiever_contact_no})
      expect(response).to have_http_status(:bad_request)
    end

    it "returns 400 and changes nothing for a duplicated key" do
      post_anonymise(%({"runId":"#{run_id}","dynamicsId":"#{SecureRandom.uuid}","dynamicsId":"#{user.stem_achiever_contact_no}"}))
      expect(response).to have_http_status(:bad_request)
      expect(user.reload.anonymised_at).to be_nil
    end

    it "returns 400 for a body that isn't JSON" do
      post_anonymise("not json")
      expect(response).to have_http_status(:bad_request)
    end

    it "returns 401 without a token" do
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no}, token: nil)
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 401 for the old API secret" do
      stub_const("ENV", ENV.to_h.merge("USER_ACHIEVEMENTS_API_SECRET" => "old-secret"))
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no}, token: "old-secret")
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 403 without the cleanse role" do
      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no}, token: entra_token(roles: []))
      expect(response).to have_http_status(:forbidden)
    end

    it "returns 503 before checking the token when the API is disabled" do
      allow(Rails.application.config).to receive(:compliance_api_enabled).and_return(false)

      post_anonymise({runId: run_id, dynamicsId: user.stem_achiever_contact_no}, token: nil)

      expect(response).to have_http_status(:service_unavailable)
      expect(response_json).to eq("message" => "Compliance API is disabled")
      expect(a_request(:get, entra_keys_url)).not_to have_been_made
      expect(user.reload.anonymised_at).to be_nil
    end
  end

  describe "throttle" do
    let(:caller_ip) { {"REMOTE_ADDR" => "203.0.113.1"} }

    around do |example|
      store = Rack::Attack.cache.store
      Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
      example.run
    ensure
      Rack::Attack.cache.store = store
    end

    # rack-attack counts in fixed one-minute windows, so time is frozen to keep
    # every request in the same window.
    it "returns 429 with Retry-After over the limit" do
      # Disabled, so each request stops at the enabled check and is cheap.
      allow(Rails.application.config).to receive(:compliance_api_enabled).and_return(false)

      freeze_time do
        Rack::Attack::COMPLIANCE_API_LIMIT.times { post_anonymise({}, token: nil, headers: caller_ip) }
        expect(response).to have_http_status(:service_unavailable)

        post_anonymise({}, token: nil, headers: caller_ip)
        expect(response).to have_http_status(:too_many_requests)
        expect(response.headers["Retry-After"]).to be_present
      end
    end

    it "counts each caller separately, even through the same Cloudflare IP" do
      allow(Rails.application.config).to receive(:compliance_api_enabled).and_return(false)
      allow(CloudflareRails::Importer).to receive(:cloudflare_ips).and_return([IPAddr.new("198.51.100.0/24")])
      # As on Heroku: the router's address, then the caller and Cloudflare.
      via_cloudflare = ->(ip) { {"REMOTE_ADDR" => "10.0.0.1", "X-Forwarded-For" => "#{ip}, 198.51.100.7"} }

      freeze_time do
        (Rack::Attack::COMPLIANCE_API_LIMIT + 1).times { post_anonymise({}, token: nil, headers: via_cloudflare.call("203.0.113.1")) }
        expect(response).to have_http_status(:too_many_requests)

        post_anonymise({}, token: nil, headers: via_cloudflare.call("203.0.113.2"))
        expect(response).to have_http_status(:service_unavailable)
      end
    end
  end
end
