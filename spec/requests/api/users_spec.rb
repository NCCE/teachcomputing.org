require "rails_helper"

RSpec.describe Api::UsersController do
  let(:user) { create(:user, email: ENV.fetch("DEFAULT_ADMIN_EMAIL")) }
  let(:activity) {
    create(
      :activity,
      programme_activities: [create(:programme_activity, programme:, activity:)]
    )
  }
  let(:programme) { create(:programme) }
  let(:enrolment) { create(:user_programme_enrolment, user:, programme:) }
  let(:uploadable_activity) { create(:activity, uploadable: true) }
  let(:achievement) do
    create(
      :achievement,
      :with_supporting_evidence,
      activity_id: uploadable_activity.id,
      user_id: user.id
    )
  end
  let(:token_headers) { {HTTP_AUTHORIZATION: "Bearer secret", HTTP_CONTENT_TYPE: "application/json"} }

  context "when token is not passed" do
    describe "GET #show" do
      before do
        get "/api/users/", params: {email: user.email}, headers: nil
      end

      it "returns 401 status" do
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  context "when the correct token is passed" do
    describe "GET #show" do
      before do
        enrolment
        achievement
        get "/api/users/", params: {email: user.email}, headers: token_headers
      end

      it "returns 201 status" do
        expect(response).to have_http_status(:ok)
      end

      it "returns the users information" do
        expect(JSON.parse(response.body)["id"]).to eq user.id
        expect(JSON.parse(response.body)["email"]).to eq user.email
        expect(JSON.parse(response.body)["stem_achiever_contact_no"]).to eq user.stem_achiever_contact_no
        expect(JSON.parse(response.body)["stem_user_id"]).to eq user.stem_user_id
      end

      it "contains the users achievements" do
        expect(JSON.parse(response.body)["achievements"].count).to eq 1
      end

      it "contains the users enrolments" do
        expect(JSON.parse(response.body)["enrolments"].count).to eq 1
      end
    end
  end
end
