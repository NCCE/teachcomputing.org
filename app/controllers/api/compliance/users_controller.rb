module Api
  module Compliance
    # Called by the central cleanse script, one D365 contact per request.
    # Based on ActionController::API, not ApiController (which accepts
    # USER_ACHIEVEMENTS_API_SECRET) or ApplicationController (which calls
    # Strapi on every request).
    class UsersController < ActionController::API
      include ComplianceApiAuthentication

      # Prepended so it runs before the token check: a disabled API answers
      # 503 without checking the token or fetching Entra's keys.
      prepend_before_action :require_compliance_api_enabled

      REQUEST_KEYS = %w[runId dynamicsId].freeze

      def anonymise
        started_at = Time.current
        body, refusal = parse_body
        return refuse_compliance_request(:bad_request, reason: refusal, oid: compliance_caller_id) if refusal

        result = Cleanse::AnonymiseContact.call(body["dynamicsId"])
        finished_at = Time.current
        response_body = {
          requestId: SecureRandom.uuid,
          runId: body["runId"],
          startedAt: started_at.utc.iso8601(3),
          finishedAt: finished_at.utc.iso8601(3),
          dynamicsId: body["dynamicsId"],
          tcUserId: result.user_id,
          status: result.status,
          reason: result.reason
        }
        log(response_body, duration_ms: ((finished_at - started_at) * 1000).round)
        render json: response_body
      end

      private

      def require_compliance_api_enabled
        return if Rails.application.config.compliance_api_enabled

        render json: {message: "Compliance API is disabled"}, status: :service_unavailable
      end

      # Reads the raw JSON rather than params, which would convert types.
      # Returns [body, nil] if the body has exactly runId and dynamicsId, both
      # non-empty strings, and otherwise [nil, reason], where the reason is
      # fixed text for the log: never the body, or JSON's error message,
      # which quotes it. A duplicated key is refused, as JSON.parse would
      # otherwise keep only its last value.
      def parse_body
        body = JSON.parse(request.raw_post, allow_duplicate_key: false)
        return [nil, "body isn't a JSON object"] unless body.is_a?(Hash)
        return [nil, "keys aren't exactly runId and dynamicsId"] unless body.keys.sort == REQUEST_KEYS.sort
        return [nil, "values aren't all non-empty strings"] unless body.values.all? { _1.is_a?(String) && !_1.empty? }

        [body, nil]
      rescue JSON::ParserError
        [nil, "body isn't valid JSON, or has a duplicated key"]
      end

      # One line per call, with no personal data. The caller IP comes from
      # Cloudflare's CF-Connecting-IP header.
      # to_json escapes control characters, so caller values can't add lines.
      def log(response_body, duration_ms:)
        fields = response_body.slice(:requestId, :runId, :dynamicsId, :tcUserId, :status, :startedAt, :finishedAt).merge(
          durationMs: duration_ms,
          callerIp: request.headers["CF-Connecting-IP"],
          callerOid: compliance_caller_id
        )
        Rails.logger.info("Compliance API anonymise #{fields.to_json}")
      end
    end
  end
end
