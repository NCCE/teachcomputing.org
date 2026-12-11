require "rails_helper"

RSpec.describe "Anonymised users" do
  let(:achiever_contact_no) { "b44cb53f-c690-4535-bd79-89e893337ec6" }
  let!(:user) { create(:user, stem_achiever_contact_no: achiever_contact_no) }

  before do
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:stem] = OmniAuth::AuthHash.new(
      provider: "stem",
      uid: "auth0|user@example.com",
      credentials: {expires_at: 1_546_601_180, token: "14849048797785647933"},
      info: {
        achiever_contact_no:,
        first_name: "Jane",
        last_name: "Doe",
        email: "user@example.com"
      }
    )
    stub_attendance_sets
    stub_delegate
    create(:primary_certificate)
    create(:secondary_certificate)
    create(:cs_accelerator)
    create(:i_belong)
    create(:a_level)
  end

  context "when a signed-in user is anonymised" do
    before do
      get callback_path
      user.anonymise!(reason: :admin_deleted)
      get dashboard_path
    end

    it "redirects them like a signed-out user" do
      expect(response).to redirect_to("/auth/stem?screen_hint=signup")
    end

    it "clears their session" do
      expect(session[:user_id]).to be_nil
    end
  end

  context "when a signed-in user isn't anonymised" do
    before do
      get callback_path
      get dashboard_path
    end

    it "shows the dashboard" do
      expect(response).to have_http_status(:ok)
    end

    it "keeps their session" do
      expect(session[:user_id]).to eq(user.id)
    end
  end
end
