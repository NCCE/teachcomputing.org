# D365 contact IDs of users with certificate activity (any programme enrolment),
# which the cleanse team removes from the anonymise list before each run.
# Achievements don't count: CPD ones sync from D365 regardless, and community
# evidence needs an enrolment. Forgotten users are left out because forget!
# replaces their contact ID with their user id.
module Cleanse
  class CertificateUserList
    HEADER = "dynamicsId"

    Result = Data.define(:contact_ids, :file_name, :summary) do
      def to_csv
        ([HEADER] + contact_ids).join("\n") + "\n"
      end
    end

    def self.call(now: Time.current)
      contact_ids = ActiveRecord::Base.while_preventing_writes do
        User.where(id: UserProgrammeEnrolment.select(:user_id))
          .where(forgotten: [false, nil]) # NULL means not forgotten
          .order(:stem_achiever_contact_no)
          .pluck(:stem_achiever_contact_no)
      end

      Result.new(
        contact_ids:,
        file_name: "tc_certificate_users_#{now.utc.strftime("%Y%m%d")}.csv",
        # Contact IDs are NOT NULL and unique, so each user is one row and none
        # is missing an ID. The cleanse team's spec asks for all four.
        summary: {
          extracted_at: now.utc.iso8601,
          users_with_certificate_activity: contact_ids.size,
          rows_in_file: contact_ids.size,
          users_without_contact_ids: 0
        }
      )
    end
  end
end
