require "rails_helper"

RSpec.describe EntraId::SigningKeys do
  subject(:signing_keys) { described_class.new(EntraIdTokenHelpers::TENANT_ID) }

  let(:cache) { ActiveSupport::Cache::MemoryStore.new }

  before do
    allow(Rails).to receive(:cache).and_return(cache)
    stub_entra_signing_keys
  end

  it "fetches the tenant's keys" do
    expect(signing_keys.call["keys"].first["kid"]).to eq(entra_test_key[:kid])
  end

  it "serves the keys from the cache after the first fetch" do
    3.times { signing_keys.call }

    expect(a_request(:get, entra_keys_url)).to have_been_made.once
  end

  it "fetches again after 24 hours" do
    signing_keys.call
    travel(24.hours + 1.second) { signing_keys.call }

    expect(a_request(:get, entra_keys_url)).to have_been_made.twice
  end

  describe "when a token's kid isn't in the cached keys" do
    let(:new_key) { JWT::JWK.new(OpenSSL::PKey::RSA.generate(2048), kid: "new-key") }

    it "fetches the keys again and caches the new set" do
      signing_keys.call
      stub_entra_signing_keys(entra_test_key, new_key)

      expect(signing_keys.call(kid_not_found: true)["keys"].pluck("kid")).to include("new-key")
      expect(signing_keys.call["keys"].pluck("kid")).to include("new-key")
    end

    it "fetches no more than once every 5 minutes" do
      signing_keys.call
      3.times { signing_keys.call(kid_not_found: true) }
      expect(a_request(:get, entra_keys_url)).to have_been_made.twice

      travel(5.minutes + 1.second) { signing_keys.call(kid_not_found: true) }
      expect(a_request(:get, entra_keys_url)).to have_been_made.times(3)
    end
  end

  it "accepts a token signed with a new key after a refetch" do
    new_key = JWT::JWK.new(OpenSSL::PKey::RSA.generate(2048), kid: "new-key")
    signing_keys.call
    stub_entra_signing_keys(entra_test_key, new_key)

    claims, = JWT.decode(entra_token(key: new_key), nil, true, algorithms: ["RS256"], jwks: signing_keys)

    expect(claims["oid"]).to eq(EntraIdTokenHelpers::CALLER_ID)
  end

  it "keeps only RSA keys, so a key of another type doesn't stop tokens being accepted" do
    keys = [entra_test_key.export, {kty: "XYZ", kid: "unknown-type"}, {kty: "EC", kid: "ec-key", crv: "P-256"}]
    stub_request(:get, entra_keys_url).to_return(status: 200, body: {keys:}.to_json)

    expect(signing_keys.call["keys"].pluck("kid")).to eq([entra_test_key[:kid]])
    claims, = JWT.decode(entra_token, nil, true, algorithms: ["RS256"], jwks: signing_keys)
    expect(claims["oid"]).to eq(EntraIdTokenHelpers::CALLER_ID)
  end

  describe "when the fetch fails" do
    it "raises FetchError on an error status" do
      stub_request(:get, entra_keys_url).to_return(status: 503)
      expect { signing_keys.call }.to raise_error(described_class::FetchError)
    end

    it "raises FetchError when the connection fails" do
      stub_request(:get, entra_keys_url).to_raise(Faraday::ConnectionFailed.new("down"))
      expect { signing_keys.call }.to raise_error(described_class::FetchError)
    end

    it "raises FetchError on a body that isn't JSON" do
      stub_request(:get, entra_keys_url).to_return(status: 200, body: "<html>")
      expect { signing_keys.call }.to raise_error(described_class::FetchError)
    end

    {
      "an object with no keys list" => {},
      "an empty keys list" => {keys: []},
      "a keys value that isn't a list" => {keys: "x"},
      "a list rather than an object" => [],
      "only keys of a type jwt can't load" => {keys: [{kty: "XYZ", kid: "test-key"}]}
    }.each do |description, body|
      it "raises FetchError on #{description}, and caches nothing" do
        stub_request(:get, entra_keys_url).to_return(status: 200, body: body.to_json)
        expect { signing_keys.call }.to raise_error(described_class::FetchError)

        stub_entra_signing_keys
        expect(signing_keys.call["keys"]).to be_present
      end
    end

    it "keeps the cached keys when a refetch gets a bad response" do
      signing_keys.call
      stub_request(:get, entra_keys_url).to_return(status: 200, body: {keys: []}.to_json)

      expect { signing_keys.call(kid_not_found: true) }.to raise_error(described_class::FetchError)
      expect(signing_keys.call["keys"].pluck("kid")).to eq([entra_test_key[:kid]])
    end

    it "caches nothing" do
      stub_request(:get, entra_keys_url).to_return(status: 503)
      expect { signing_keys.call }.to raise_error(described_class::FetchError)

      stub_entra_signing_keys
      expect(signing_keys.call["keys"]).to be_present
    end
  end
end
