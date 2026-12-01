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
  let(:summary) { described_class.summary(now:) }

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

  it "leaves out users with no enrolment" do
    expect(result.contact_ids).not_to include(user_without_enrolment.stem_achiever_contact_no)
  end

  it "leaves out users who have already been forgotten" do
    forgotten_user = enrolment_in_state(:enrolled).user
    forgotten_user.forget!

    expect(result.contact_ids).not_to include(forgotten_user.reload.stem_achiever_contact_no)
  end

  it "includes a user whose forgotten flag is NULL" do
    enrolled_user.update_column(:forgotten, nil)

    expect(result.contact_ids).to include(enrolled_user.stem_achiever_contact_no)
    expect(summary).to include(users_with_certificate_activity: 5)
  end

  it "lists a user with several enrolments once" do
    create(:user_programme_enrolment, user: enrolled_user)

    expect(result.contact_ids.count(enrolled_user.stem_achiever_contact_no)).to eq(1)
  end

  it "returns trimmed, lower-case IDs sorted ascending" do
    expect(result.contact_ids).to eq(result.contact_ids.sort)
    expect(result.contact_ids).to all(match(/\A[0-9a-f-]{36}\z/))
  end

  it "returns lower-case IDs even when a contact ID was saved in upper case" do
    enrolled_user.update_column(:stem_achiever_contact_no, enrolled_user.stem_achiever_contact_no.upcase)

    expect(result.contact_ids).to include(enrolled_user.reload.stem_achiever_contact_no.downcase)
  end

  it "runs while preventing writes" do
    expect(ActiveRecord::Base).to receive(:while_preventing_writes).and_call_original

    result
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

  describe ".summary" do
    it "gives the extract time and the counts from spec section 4.3, and nothing else" do
      expect(summary).to eq(
        extracted_at: "2026-12-01T09:30:00Z",
        users_with_certificate_activity: 5,
        rows_in_file: 5,
        users_without_contact_id: 0
      )
    end

    it "has a rows_in_file count that matches the rows in the CSV" do
      expect(summary[:rows_in_file]).to eq(result.to_csv.lines.size - 1)
    end

    it "runs while preventing writes" do
      expect(ActiveRecord::Base).to receive(:while_preventing_writes).and_call_original

      summary
    end
  end
end
