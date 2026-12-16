require "rails_helper"

RSpec.describe SupportAudit, type: :model do
  let(:default_user) { create(:user, email: "admin@example.com") }
  let(:user) { create(:user) }
  let(:affected_user) { create(:user) }
  let(:authoriser) { create(:authoriser) }
  let(:support_audit) { build(:support_audit, user: nil, affected_user: nil, authoriser: authoriser) }

  describe "associations" do
    it { is_expected.to belong_to(:user).optional }
    it { is_expected.to belong_to(:affected_user).class_name("User").with_foreign_key(:affected_user_id).optional }
    it { is_expected.to belong_to(:authoriser).optional }
  end

  describe "validations" do
    context "on update" do
      before { support_audit.save! }

      it "validates presence of authoriser_id" do
        expect(support_audit).to validate_presence_of(:authoriser_id).on(:update)
      end

      it "validates presence of comment" do
        expect(support_audit).to validate_presence_of(:comment).on(:update)
      end
    end
  end

  describe "callbacks" do
    before do
      allow(User).to receive(:find_by_email).and_return(default_user)
    end

    context "before_create" do
      it "adds actuating user details" do
        support_audit.save!
        expect(support_audit.user_id).to eq(default_user.id)
        expect(support_audit.username).to eq(default_user.email)
        expect(support_audit.user_type).to eq("teachcomputing")
      end

      it "adds affected user details" do
        support_audit.auditable = user
        support_audit.save!
        expect(support_audit.affected_user_id).to eq(user.id)
      end
    end
  end

  describe ".scrub_user_personal_data!" do
    let(:marker) { User::ANONYMISED_MARKER }
    let(:ticket_id) { SecureRandom.uuid }
    let(:user) { create(:user, first_name: "Ada", last_name: "Lovelace", stem_user_id: nil) }
    let(:audit) do
      user.update!(first_name: "Grace", last_name: "Hopper", stem_user_id: SecureRandom.uuid, stem_achiever_contact_no: SecureRandom.uuid)
      user.audits.last.tap do |audit|
        audit.update_columns(remote_address: "203.0.113.7", comment: "Name corrected at the user's request", ticket_id:, authoriser_id: authoriser.id)
      end
    end

    def scrub
      described_class.where(id: audit.id).scrub_user_personal_data!
      audit.reload
    end

    it "replaces the old and new names with the marker" do
      expect(scrub.audited_changes).to include(
        "first_name" => [marker, marker],
        "last_name" => [marker, marker]
      )
    end

    it "replaces a STEM user ID with the marker and keeps a null as it is" do
      expect(scrub.audited_changes["stem_user_id"]).to eq([nil, marker])
    end

    it "keeps the contact number change" do
      contact_change = audit.audited_changes["stem_achiever_contact_no"]

      expect(scrub.audited_changes["stem_achiever_contact_no"]).to eq(contact_change)
    end

    it "clears the IP address" do
      expect(scrub.remote_address).to be_nil
    end

    it "keeps when the change happened, the ticket, the authoriser and the comment" do
      kept = %w[created_at ticket_id authoriser_id comment auditable_id auditable_type action version]
      before = audit.attributes.slice(*kept)

      expect(scrub.attributes.slice(*kept)).to eq(before)
    end

    it "changes nothing when run again" do
      scrub

      expect { scrub }.not_to change { audit.reload.attributes }
    end

    it "leaves audits outside the relation unchanged" do
      other = create(:support_audit, remote_address: "198.51.100.1")

      expect { scrub }.not_to change { other.reload.attributes }
    end

    it "leaves empty audited changes as they are" do
      audit.update_columns(audited_changes: {})

      expect(scrub.audited_changes).to eq({})
    end

    it "leaves null audited changes as they are and still clears the IP address" do
      audit.update_columns(audited_changes: nil)

      expect(scrub).to have_attributes(audited_changes: nil, remote_address: nil)
    end
  end
end
