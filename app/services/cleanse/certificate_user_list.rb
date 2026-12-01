# D365 contact IDs of users with certificate activity (any programme enrolment),
# which the cleanse team removes from the anonymise list before each run.
# Achievements don't count: CPD ones sync from D365 regardless, and community
# evidence needs an enrolment. Forgotten users are left out because forget!
# replaces their contact ID with their user id.
module Cleanse
  class CertificateUserList
    HEADER = "dynamicsId"

    # `forgotten` is nullable; NULL means not forgotten.
    NOT_FORGOTTEN = {forgotten: [false, nil]}.freeze

    Result = Data.define(:contact_ids, :file_name, :summary) do
      def to_csv
        ([HEADER] + contact_ids).join("\n") + "\n"
      end
    end

    def self.call(**) = new(**).call

    def initialize(now: Time.current)
      @now = now
    end

    # IDs and summary (spec 4.3) come from one snapshot, so they always match.
    def call
      consistent_snapshot do
        ActiveRecord::Base.while_preventing_writes do
          contact_ids = active_users
            .order(:stem_achiever_contact_no)
            .pluck(:stem_achiever_contact_no)

          Result.new(contact_ids:, file_name:, summary: summary_for(contact_ids))
        end
      end
    end

    private

    attr_reader :now

    # Contact IDs are NOT NULL, so users_without_contact_id is always 0. Kept
    # because the spec asks for it.
    def summary_for(contact_ids)
      {
        extracted_at: now.utc.iso8601,
        users_with_certificate_activity: active_users.count,
        rows_in_file: contact_ids.size,
        users_without_contact_id: active_users.where(stem_achiever_contact_no: nil).count
      }
    end

    def file_name
      "tc_certificate_users_#{now.utc.strftime("%Y%m%d")}.csv"
    end

    def active_users
      User.where(id: UserProgrammeEnrolment.select(:user_id)).where(NOT_FORGOTTEN)
    end

    # Isolation can't be set inside an open transaction (e.g. transactional specs).
    def consistent_snapshot(&)
      if ActiveRecord::Base.connection.transaction_open?
        yield
      else
        ActiveRecord::Base.transaction(isolation: :repeatable_read, &)
      end
    end
  end
end
