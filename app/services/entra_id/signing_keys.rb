module EntraId
  # The public keys Entra ID signs a tenant's access tokens with, cached.
  # Used as the jwks loader for JWT.decode.
  class SigningKeys
    class FetchError < StandardError; end

    CACHE_TTL = 24.hours
    # Entra rotates keys without notice, so a token with an unknown kid fetches
    # the keys again. Limiting how often stops made-up kids forcing a fetch on
    # every request.
    REFETCH_INTERVAL = 5.minutes

    def initialize(tenant_id)
      @tenant_id = tenant_id
    end

    def call(options = {})
      if options[:kid_not_found] && refetch_allowed?
        fetch.tap { Rails.cache.write(cache_key, _1, expires_in: CACHE_TTL) }
      else
        Rails.cache.fetch(cache_key, expires_in: CACHE_TTL) { fetch }
      end
    end

    private

    def cache_key
      "entra_id/signing_keys/#{@tenant_id}"
    end

    # Writes only if the marker isn't there, so at most one refetch happens
    # per interval across all dynos.
    def refetch_allowed?
      Rails.cache.write("#{cache_key}/refetched", true, expires_in: REFETCH_INTERVAL, unless_exist: true)
    end

    def fetch
      response = Faraday.get("#{AccessToken::AUTHORITY}/#{@tenant_id}/discovery/v2.0/keys") { _1.options.timeout = 5 }
      raise FetchError, "Entra ID signing keys returned HTTP #{response.status}" unless response.success?

      JSON.parse(response.body)
    rescue Faraday::Error, JSON::ParserError => e
      raise FetchError, e.message
    end
  end
end
