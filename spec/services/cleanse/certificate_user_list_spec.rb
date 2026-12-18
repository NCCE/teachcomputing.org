require "rails_helper"

RSpec.describe Cleanse::CertificateUserList do
  def enrolment_in_state(state, **attrs)
    create(:user_programme_enrolment, **attrs).tap do |enrolment|
      next if state == :enrolled

      create(:user_programme_enrolment_transition, state, :most_recent, user_programme_enrolment: enrolment)
    end
  end

  let(:now) { Time.utc(2026, 12, 1, 9, 30) }
  let(:result) { described_class.call(now:) }
  let(:summary) { result.summary }

  let!(:enrolled_user) { enrolment_in_state(:enrolled).user }
  let!(:pending_user) { enrolment_in_state(:pending).user }
  let!(:complete_user) { enrolment_in_state(:complete).user }
  let!(:unenrolled_user) { enrolment_in_state(:unenrolled).user }
  let!(:auto_enrolled_user) { enrolment_in_state(:enrolled, auto_enrolled: true).user }
  let!(:user_without_enrolment) { create(:user) }

  it "includes a user in every enrolment state, including auto-enrolled" do
    expected = [enrolled_user, pending_user, complete_user, unenrolled_user, auto_enrolled_user]
      .map(&:stem_achiever_contact_no)

    expect(result.contact_ids).to match_array(expected)
  end

  it "leaves out users with no enrolment or other certificate activity" do
    expect(result.contact_ids).not_to include(user_without_enrolment.stem_achiever_contact_no)
  end

  context "with certificate activity but no enrolment" do
    def without_enrolment(user)
      expect(user.user_programme_enrolments).to be_empty
      user
    end

    it "includes a user with an assessment attempt" do
      user = without_enrolment(create(:assessment_attempt).user)

      expect(result.contact_ids).to include(user.stem_achiever_contact_no)
    end

    it "includes a user with a questionnaire response" do
      user = without_enrolment(create(:questionnaire_response).user)

      expect(result.contact_ids).to include(user.stem_achiever_contact_no)
    end

    it "includes a user with an achievement with evidence" do
      user = without_enrolment(create(:achievement, evidence: ["https://example.com/evidence"]).user)

      expect(result.contact_ids).to include(user.stem_achiever_contact_no)
    end

    it "includes a user with an achievement with self-verification info" do
      user = without_enrolment(create(:achievement, self_verification_info: "Ran a coding club").user)

      expect(result.contact_ids).to include(user.stem_achiever_contact_no)
    end

    it "includes a user with an achievement with uploaded supporting evidence" do
      user = without_enrolment(create(:achievement, :with_supporting_evidence).user)

      expect(result.contact_ids).to include(user.stem_achiever_contact_no)
    end

    it "leaves out a user whose achievements have no evidence" do
      user = without_enrolment(create(:achievement).user)
      create(:achievement, user:, self_verification_info: "  ")

      expect(result.contact_ids).not_to include(user.stem_achiever_contact_no)
    end

    it "leaves out an anonymised user" do
      user = without_enrolment(create(:assessment_attempt).user)
      create(:questionnaire_response, user:)
      create(:achievement, user:, evidence: ["https://example.com/evidence"])
      user.anonymise!(reason: :retention_cleanse)

      expect(result.contact_ids).not_to include(user.stem_achiever_contact_no)
    end
  end

  it "lists a user with several kinds of certificate activity once" do
    create(:assessment_attempt, user: enrolled_user)
    create(:questionnaire_response, user: enrolled_user)
    create(:achievement, user: enrolled_user, evidence: ["https://example.com/evidence"])

    expect(result.contact_ids.count(enrolled_user.stem_achiever_contact_no)).to eq(1)
    expect(summary).to include(users_with_certificate_activity: 5, rows_in_file: 5)
  end

  it "leaves out users who have already been anonymised" do
    anonymised_user = enrolment_in_state(:enrolled).user
    anonymised_user.anonymise!(reason: :retention_cleanse)

    expect(result.contact_ids).not_to include(anonymised_user.stem_achiever_contact_no)
    expect(summary).to include(users_with_certificate_activity: 5)
  end

  it "lists a user with several enrolments once" do
    create(:user_programme_enrolment, user: enrolled_user)

    expect(result.contact_ids.count(enrolled_user.stem_achiever_contact_no)).to eq(1)
  end

  it "returns lower-case IDs sorted ascending" do
    expect(result.contact_ids).to eq(result.contact_ids.sort)
    expect(result.contact_ids).to all(match(/\A[0-9a-f-]{36}\z/))
  end

  it "reads the users while preventing writes" do
    preventing_writes = []
    record = ->(*, payload) { preventing_writes << ActiveRecord::Base.current_preventing_writes if payload[:sql].include?("stem_achiever_contact_no") }

    ActiveSupport::Notifications.subscribed(record, "sql.active_record") { result }

    expect(preventing_writes).to eq([true])
  end

  describe "#to_csv" do
    it "has a dynamicsId header and one ID per row, and nothing else" do
      lines = result.to_csv.lines(chomp: true)

      expect(lines.first).to eq("dynamicsId")
      expect(lines.drop(1)).to eq(result.contact_ids)
    end

    it "is identical across runs on unchanged data" do
      expect(described_class.call.to_csv).to eq(described_class.call.to_csv)
    end
  end

  describe "#file_name" do
    it "is dated with the extract day in UTC" do
      expect(result.file_name).to eq("tc_certificate_users_20261201.csv")
    end
  end

  describe "#summary" do
    it "gives the extract time and the counts, and nothing else" do
      expect(summary).to eq(
        extracted_at: "2026-12-01T09:30:00Z",
        users_with_certificate_activity: 5,
        rows_in_file: 5,
        users_without_contact_ids: 0
      )
    end

    it "has a rows_in_file count that matches the rows in the CSV" do
      expect(summary[:rows_in_file]).to eq(result.to_csv.lines.size - 1)
    end
  end
end
