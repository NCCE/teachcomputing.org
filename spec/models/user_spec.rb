require "rails_helper"

RSpec.describe User do
  let(:stem_credentials) do
    OmniAuth::AuthHash.new(expires: true,
      expires_at: Time.zone.now.to_i,
      refresh_token: "7bf7e7c2eb515fbc5ba4d2f7b3e8bn",
      token: "cd355fc7dccd9c7bb7e2c29f4be3f")
  end
  let(:stem_info) do
    OmniAuth::AuthHash::InfoHash.new(
      achiever_contact_no: "ca432eb9-9b34-46db-afbb-fbd1efa89e6b",
      email: "user@example.com",
      first_name: "Jane",
      last_name: "Doe",
      stem_user_id: "id-stem-user"
    )
  end
  let(:stem_info_blank_org) do
    OmniAuth::AuthHash::InfoHash.new(
      achiever_contact_no: "ca432eb9-9b34-46db-afbb-fbd1efa89e6b",
      achiever_organisation_no: "",
      email: "user2@example.com",
      first_name: "Jane",
      last_name: "Doe",
      stem_user_id: "id-stem-user"
    )
  end
  let(:uid) { "id-stem-user" }
  let(:user) { described_class.from_auth(uid, stem_credentials, stem_info) }

  describe "validations" do
    before do
      user
    end

    it { is_expected.to validate_presence_of(:first_name) }
    it { is_expected.to validate_presence_of(:last_name) }
    it { is_expected.to validate_presence_of(:stem_achiever_contact_no) }
    it { is_expected.to validate_presence_of(:stem_credentials_access_token) }
    it { is_expected.to validate_presence_of(:stem_credentials_expires_at) }
    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_uniqueness_of(:stem_achiever_contact_no).case_insensitive }
    it { is_expected.to validate_uniqueness_of(:stem_user_id).allow_nil }
    it { is_expected.to validate_uniqueness_of(:teacher_reference_number) }
  end

  describe "defaults" do
    it "sets forgotten to false by default" do
      expect(user.forgotten).to be false
    end
  end

  describe "encryption" do
    it "encrypts stem_credentials_access_token" do
      expect(user.stem_credentials_access_token).not_to be_nil
      expect(user.encrypted_stem_credentials_access_token).not_to eq user.stem_credentials_access_token
    end

    it "encrypts stem_credentials_refresh_token" do
      expect(user.stem_credentials_refresh_token).not_to be_nil
      expect(user.encrypted_stem_credentials_refresh_token).not_to eq user.stem_credentials_refresh_token
    end
  end

  describe "associations" do
    it "has_many achievements" do
      expect(user).to have_many(:achievements)
    end

    it "has_many activities through achievements" do
      expect(user).to have_many(:activities).through(:achievements)
    end

    it "has_many programmes through achievements" do
      expect(user).to have_many(:programmes).through(:user_programme_enrolments)
    end

    it "has_many resource_users" do
      expect(user).to have_many(:resource_users)
    end

    it "has_many questionnaire_responses" do
      expect(user).to have_many(:questionnaire_response)
    end

    it "has_many feedback_comments" do
      expect(user).to have_many(:feedback_comments)
    end
  end

  describe "after_create" do
    it "schedules FetchUsersCompletedCoursesFromAchieverJob" do
      user = build(:user)
      expect do
        user.save
      end.to have_enqueued_job(Achiever::FetchUsersCompletedCoursesFromAchieverJob)
    end
  end

  describe "#from_auth" do
    it "has the correct id" do
      expect(user.stem_user_id).to eq "id-stem-user"
    end

    it "has the correct first name" do
      expect(user.first_name).to eq "Jane"
    end

    it "has the correct last name" do
      expect(user.last_name).to eq "Doe"
    end

    it "has the correct email" do
      expect(user.email).to eq "user@example.com"
    end

    it "has the correct achiver contact number" do
      expect(user.stem_achiever_contact_no).to eq "ca432eb9-9b34-46db-afbb-fbd1efa89e6b"
    end

    it "has the correct token" do
      expect(user.stem_credentials_access_token).to eq "cd355fc7dccd9c7bb7e2c29f4be3f"
    end

    it "has the correct refresh token" do
      expect(user.stem_credentials_refresh_token).to eq "7bf7e7c2eb515fbc5ba4d2f7b3e8bn"
    end

    it "has the correct expires at" do
      expect(user.stem_credentials_expires_at).to be_today
    end

    it "has the last sign in date set" do
      expect(user.last_sign_in_at).to be_today
    end

    it "if achiever_organisation_no is blank it get sets to nil" do
      new_user = described_class.from_auth(uid, stem_credentials, stem_info_blank_org)
      expect(new_user.stem_achiever_organisation_no).to be_nil
    end
  end

  describe "#forget!" do
    context "when the user has not been forgotten" do
      let(:random_hex) { SecureRandom.hex(8) }
      let(:current_datetime) { DateTime.now }

      before do
        allow(SecureRandom).to receive(:hex).and_return(random_hex)
        allow(DateTime).to receive(:now).and_return(current_datetime)
        user.achievements << create(:achievement, :with_supporting_evidence)
        user.forget!
      end

      it "sets forgotten to true" do
        expect(user.forgotten).to be true
      end

      it "sets email to devnull address" do
        expect(user.email).to eq("#{user.id}@devnull-ncce.slcs.ac.uk")
      end

      it "sets stem_credentials_expires_at to current datetime" do
        expect(user.stem_credentials_expires_at).to eq(current_datetime)
      end

      it "sets future_learn_organisation_memberships to an empty array" do
        expect(user.future_learn_organisation_memberships).to eq([])
      end

      it "sets last_sign_in_at to nil" do
        expect(user.last_sign_in_at).to be_nil
      end

      it "sets stem_credentials_access_token to a random hex" do
        expect(user.stem_credentials_access_token).to eq(random_hex)
      end

      it "sets stem_credentials_refresh_token to a random hex" do
        expect(user.stem_credentials_refresh_token).to eq(random_hex)
      end

      it "purges attachments from achievements" do
        user.achievements.with_attachments.each do |achievement|
          expect(achievement.supporting_evidence.attachments).to be_empty
        end
      end
    end

    context "when the user has already been forgotten" do
      before do
        user.update(forgotten: true)
      end

      it "does not modify the user" do
        expect { user.forget! }.not_to change { user.attributes }
      end
    end

    it "does not change anonymised_at or anonymised_reason" do
      anonymised_at = 1.day.ago.change(usec: 0)
      user.update_columns(anonymised_at:, anonymised_reason: "admin_deleted")

      user.forget!

      expect(user.reload).to have_attributes(anonymised_at:, anonymised_reason: "admin_deleted")
    end
  end

  describe "#anonymise!" do
    let(:anonymised_fields) do
      %w[
        first_name last_name school_name email
        teacher_reference_number stem_user_id auth0_id
        encrypted_stem_credentials_access_token encrypted_stem_credentials_access_token_iv
        encrypted_stem_credentials_refresh_token encrypted_stem_credentials_refresh_token_iv
        stem_credentials_expires_at future_learn_organisation_memberships
        forgotten anonymised_at anonymised_reason
      ]
    end
    let(:kept_fields) do
      %w[
        id stem_achiever_contact_no stem_achiever_organisation_no
        created_at updated_at last_sign_in_at
      ]
    end
    let!(:user) do
      create(:user,
        first_name: "Ada",
        last_name: "Lovelace",
        school_name: "Analytical Engine Academy",
        email: "ada@example.com",
        teacher_reference_number: "1234567",
        auth0_id: "auth0|ada",
        stem_achiever_organisation_no: "org-123",
        stem_credentials_expires_at: 1.day.from_now,
        future_learn_organisation_memberships: ["Some organisation"])
    end

    it "covers every column of users" do
      expect(anonymised_fields + kept_fields).to match_array(described_class.column_names)
    end

    it "is the only way to set the reason" do
      expect(user).not_to respond_to(:retention_cleanse!, :admin_deleted!)
    end

    context "when the user has not been anonymised" do
      let!(:before) { user.reload.attributes }

      it "returns true" do
        expect(user.anonymise!(reason: :retention_cleanse)).to be true
      end

      it "anonymises the personal fields" do
        freeze_time do
          user.anonymise!(reason: :retention_cleanse)
          user.reload

          expect(user).to have_attributes(
            first_name: User::ANONYMISED_MARKER,
            last_name: User::ANONYMISED_MARKER,
            school_name: User::ANONYMISED_MARKER,
            email: User::ANONYMISED_MARKER,
            teacher_reference_number: nil,
            stem_user_id: nil,
            auth0_id: nil,
            encrypted_stem_credentials_access_token: nil,
            encrypted_stem_credentials_access_token_iv: nil,
            encrypted_stem_credentials_refresh_token: nil,
            encrypted_stem_credentials_refresh_token_iv: nil,
            stem_credentials_expires_at: Time.current,
            future_learn_organisation_memberships: [],
            forgotten: true,
            anonymised_at: Time.current,
            anonymised_reason: "retention_cleanse"
          )
        end
      end

      it "records admin_deleted as the reason when given" do
        user.anonymise!(reason: :admin_deleted)

        expect(user.reload.anonymised_reason).to eq("admin_deleted")
      end

      it "raises and changes nothing for an unknown reason" do
        expect { user.anonymise!(reason: :tidy_up) }.to raise_error(ArgumentError)
        expect(user.reload.attributes).to eq(before)
      end

      it "keeps the kept fields unchanged" do
        user.anonymise!(reason: :retention_cleanse)

        expect(user.reload.attributes.slice(*kept_fields)).to eq(before.slice(*kept_fields))
      end

      it "leaves none of the original values in the anonymised fields" do
        original_values = before.slice(*anonymised_fields).values.flatten.compact - [false]

        user.anonymise!(reason: :retention_cleanse)

        anonymised_values = user.reload.attributes.slice(*anonymised_fields).values.flatten
        expect(anonymised_values & original_values).to be_empty
      end

      it "updates the in-memory record" do
        user.anonymise!(reason: :retention_cleanse)

        expect(user).to have_attributes(first_name: User::ANONYMISED_MARKER, forgotten: true)
      end

      it "writes no audit rows" do
        expect { user.anonymise!(reason: :retention_cleanse) }.not_to change(Audited::Audit, :count)
      end

      it "queues no jobs or mail" do
        expect { user.anonymise!(reason: :retention_cleanse) }.not_to have_enqueued_job
      end

      it "sends no mail" do
        expect { user.anonymise!(reason: :retention_cleanse) }.not_to change(ActionMailer::Base.deliveries, :count)
      end

      it "leaves records in other tables unchanged" do
        achievement = create(:achievement, :with_supporting_evidence, user:)
        enrolment = create(:user_programme_enrolment, user:)
        achievement_before = achievement.reload.attributes
        enrolment_before = enrolment.reload.attributes

        user.anonymise!(reason: :retention_cleanse)

        expect(achievement.reload.attributes).to eq(achievement_before)
        expect(enrolment.reload.attributes).to eq(enrolment_before)
        expect(achievement.supporting_evidence).to be_attached
      end
    end

    context "when the user has already been anonymised" do
      before { user.anonymise!(reason: :retention_cleanse) }

      it "returns false and changes nothing, including anonymised_at" do
        travel 1.hour do
          expect { expect(user.anonymise!(reason: :retention_cleanse)).to be false }
            .not_to change { user.reload.attributes }
        end
      end
    end

    context "when the user was forgotten with forget!" do
      before { user.forget! }

      it "anonymises the user and sets anonymised_at" do
        freeze_time do
          expect(user.anonymise!(reason: :retention_cleanse)).to be true

          expect(user.reload).to have_attributes(
            first_name: User::ANONYMISED_MARKER,
            email: User::ANONYMISED_MARKER,
            forgotten: true,
            anonymised_at: Time.current
          )
        end
      end
    end

    it "can't have only one of anonymised_at and anonymised_reason set" do
      expect { user.update_column(:anonymised_at, Time.current) }
        .to raise_error(ActiveRecord::StatementInvalid, /users_anonymised_reason_and_anonymised_at_set_together/)
    end

    context "when two calls overlap" do
      it "only one of them anonymises the user" do
        first = described_class.find(user.id)
        second = described_class.find(user.id)

        expect([first.anonymise!(reason: :retention_cleanse), second.anonymise!(reason: :retention_cleanse)]).to eq([true, false])
      end
    end
  end

  describe "#enrolments" do
    it "returns UserProgrammeEnrolments for the given user" do
      enrolment = create(:user_programme_enrolment, user_id: user.id)
      expect(user.enrolments).to include enrolment
    end
  end

  describe "#programme_enrolment_state" do
    context "when user is enrolled to the programme" do
      it "returns programme enrolment state" do
        programme = create(:programme)
        create(:user_programme_enrolment, user_id: user.id, programme_id: programme.id)
        expect(user.programme_enrolment_state(programme.id)).to eq "enrolled"
      end
    end

    context "when user is not enrolled to the programme" do
      it "returns not enrolled" do
        programme = create(:programme)
        expect(user.programme_enrolment_state(programme.id)).to eq "Not enrolled"
      end
    end
  end

  describe "#programme_pathway" do
    let(:programme) { create(:cs_accelerator) }

    it "returns nil when user not enrolled" do
      expect(user.programme_pathway(programme)).to be_nil
    end

    it "returns nil when user is not on a pathway for that programme" do
      create(:user_programme_enrolment, user_id: user.id, programme_id: programme.id, pathway: nil)
      expect(user.programme_pathway(programme)).to be_nil
    end

    it "returns pathway when user is on a pathway for that programme" do
      pathway = create(:pathway, programme:)
      create(:user_programme_enrolment, user_id: user.id, programme_id: programme.id, pathway_id: pathway.id)
      expect(user.programme_pathway(programme)).not_to be_nil
      expect(user.programme_pathway(programme)).to eq(pathway)
    end
  end

  describe "#enrolled_on_programme_pathway?" do
    let(:programme) { create(:programme) }
    let(:pathway) { create(:pathway) }

    context "when the user is enrolled" do
      let!(:user_programme_enrolemnt) { create(:user_programme_enrolment, programme:, pathway:, user:) }
      it "should return true" do
        expect(user.enrolled_on_programme_pathway?(programme:, pathway:)).to be true
      end
    end

    context "when the user is not enrolled" do
      it "should return true" do
        expect(user.enrolled_on_programme_pathway?(programme:, pathway:)).to be false
      end
    end
  end
end
