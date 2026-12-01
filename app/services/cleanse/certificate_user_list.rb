# "Cleanse" here means the scheduled anonymisation of inactive Teach Computing
# users, run by the STEM Learning cleanse team from CRUP and D365. It is not
# about fixing data quality.
#
# Before each run, the cleanse team needs the D365 contact IDs of every user
# with certificate activity. Those IDs are removed from the anonymise list,
# which protects those users from the cleanse.
#
# Certificate activity means at least one programme enrolment, in any state,
# auto-enrolled or not. Achievements are not counted: CPD achievements sync
# from D365 at sign-in whatever the user does, and community evidence can only
# be submitted through a certificate the user has enrolled on.
#
# Users who have already been forgotten are left out. `User#forget!` keeps
# their enrolments but overwrites `stem_achiever_contact_no` with their own id,
# so they would otherwise add a value that is not a real D365 contact ID.
module Cleanse
  class CertificateUserList
    HEADER = "dynamicsId"

    # `forgotten` is nullable, and `forgotten = false` would drop NULLs, leaving
    # those users unprotected. Treat NULL as not forgotten.
    NOT_FORGOTTEN = {forgotten: [false, nil]}.freeze

    Result = Data.define(:contact_ids, :file_name) do
      def to_csv
        ([HEADER] + contact_ids).join("\n") + "\n"
      end
    end

    def self.call(**) = new(**).call

    def self.summary(**) = new(**).summary

    def initialize(now: Time.current)
      @now = now
    end

    # stem_achiever_contact_no is a Postgres uuid with a unique index, so the
    # values are already trimmed, lower case and distinct. No clean-up needed.
    def call
      ActiveRecord::Base.while_preventing_writes do
        contact_ids = active_users
          .order(:stem_achiever_contact_no)
          .pluck(:stem_achiever_contact_no)

        Result.new(contact_ids:, file_name:)
      end
    end

    # The extract summary from spec section 4.3, for the cleanse team to check
    # the CSV against. Every user has a contact ID (the column is NOT NULL and
    # unique), so rows_in_file equals users_with_certificate_activity and
    # users_without_contact_id is always 0. Both are reported because the spec
    # asks for them.
    def summary
      consistent_snapshot do
        ActiveRecord::Base.while_preventing_writes do
          {
            extracted_at: now.utc.iso8601,
            users_with_certificate_activity: active_users.count,
            rows_in_file: active_users.count,
            users_without_contact_id: active_users.where(stem_achiever_contact_no: nil).count
          }
        end
      end
    end

    private

    attr_reader :now

    def file_name
      "tc_certificate_users_#{now.utc.strftime("%Y%m%d")}.csv"
    end

    def active_users
      User.where(id: UserProgrammeEnrolment.select(:user_id)).where(NOT_FORGOTTEN)
    end

    # Runs the count queries against one snapshot, so the totals agree with each
    # other. Isolation can only be set on an outermost transaction, so inside an
    # existing one (such as a transactional spec) the block runs in that instead.
    def consistent_snapshot(&)
      if ActiveRecord::Base.connection.transaction_open?
        yield
      else
        ActiveRecord::Base.transaction(isolation: :repeatable_read, &)
      end
    end
  end
end
