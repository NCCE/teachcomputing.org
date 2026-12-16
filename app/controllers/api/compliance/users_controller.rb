module Api
  module Compliance
    # Called by the central cleanse script, one D365 contact per request.
    # Based on ActionController::API, not ApiController (which accepts
    # USER_ACHIEVEMENTS_API_SECRET) or ApplicationController (which calls
    # Strapi on every request).
    class UsersController < ActionController::API
      include ComplianceApiAuthentication

      REQUEST_KEYS = %w[runId dynamicsId].freeze

      def anonymise
        started_at = Time.current
        body = parse_body
        return render json: {message: "Invalid request body"}, status: :bad_request unless body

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

      # Reads the raw JSON rather than params, which would convert types.
      # Returns nil unless the body has exactly runId and dynamicsId, both
      # non-empty strings.
      def parse_body
        body = JSON.parse(request.raw_post)
        return unless body.is_a?(Hash) && body.keys.sort == REQUEST_KEYS.sort
        return unless body.values.all? { _1.is_a?(String) && !_1.empty? }

        body
      rescue JSON::ParserError
        nil
      end

      # One line per call, with no personal data. The caller IP comes from
      # Cloudflare's CF-Connecting-IP header.
      # to_json escapes control characters, so caller values can't add lines.
      def log(response_body, duration_ms:)
        fields = response_body.slice(:requestId, :runId, :dynamicsId, :tcUserId, :status).merge(
          durationMs: duration_ms,
          callerIp: request.headers["CF-Connecting-IP"],
          callerOid: compliance_caller_id
        )
        Rails.logger.info("Compliance API anonymise #{fields.to_json}")
      end
    end
  end
end
