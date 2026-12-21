module Cleanse
  # Anonymises the Teach Computing user with a D365 contact ID, for the
  # central cleanse script. Returns a Result whose status is one of the
  # compliance API's response statuses.
  class AnonymiseContact
    Result = Data.define(:status, :user_id, :reason)

    # Fixed, so no database message (which can hold personal data) reaches
    # the caller. "Nothing changed" holds because anonymise! writes in one
    # statement or transaction, with one exception: if its reload fails after
    # the write, the user was anonymised but the call still returns error. A
    # re-run then returns already_anonymised, so the script recovers.
    ERROR_REASON = "database error; nothing changed".freeze
    UUID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

    def self.call(dynamics_id)
      new(dynamics_id).call
    end

    def initialize(dynamics_id)
      @contact_no = dynamics_id.strip.downcase
    end

    def call
      # Postgres rejects a non-UUID for a uuid column, so it can't match anyone.
      return result("not_found") unless @contact_no.match?(UUID)

      user = User.find_by(stem_achiever_contact_no: @contact_no)
      return result("not_found") unless user

      if user.anonymise!(reason: :retention_cleanse)
        result("anonymised", user)
      else
        result("already_anonymised", user)
      end
    rescue ActiveRecord::ActiveRecordError => e
      # Not capture_exception: the message would repeat the values that failed.
      Sentry.capture_message("Cleanse anonymise failed: #{e.class}", extra: {tc_user_id: user&.id})
      result("error", user, reason: ERROR_REASON)
    end

    private

    def result(status, user = nil, reason: nil)
      Result.new(status:, user_id: user&.id, reason:)
    end
  end
end
