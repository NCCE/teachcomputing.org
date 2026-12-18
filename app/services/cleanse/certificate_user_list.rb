# D365 contact IDs of users with certificate activity, which the cleanse team
# removes from the anonymise list before each run. A user counts if they have a
# programme enrolment in any state, an assessment attempt, a questionnaire
# response or an achievement with evidence; older data can have the others
# without an enrolment. Achievements without evidence don't count, as CPD ones
# sync from D365 for everyone. Anonymised users are already cleansed.
module Cleanse
  class CertificateUserList
    HEADER = "dynamicsId"

    EVIDENCED_ACHIEVEMENT = <<~SQL.squish
      achievements.evidence <> '[]'
      OR BTRIM(achievements.self_verification_info) <> ''
      OR active_storage_attachments.id IS NOT NULL
    SQL

    Result = Data.define(:contact_ids, :file_name, :summary) do
      def to_csv
        ([HEADER] + contact_ids).join("\n") + "\n"
      end
    end

    def self.call(now: Time.current)
      contact_ids = ActiveRecord::Base.while_preventing_writes do
        certificate_users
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

    def self.certificate_users
      [
        UserProgrammeEnrolment.all,
        AssessmentAttempt.all,
        QuestionnaireResponse.all,
        Achievement.left_joins(:supporting_evidence_attachment).where(EVIDENCED_ACHIEVEMENT)
      ].map { |records| User.where(id: records.select(:user_id)) }
        .reduce(:or)
        .merge(User.not_anonymised)
    end
    private_class_method :certificate_users
  end
end
