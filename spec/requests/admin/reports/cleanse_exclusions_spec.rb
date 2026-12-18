require "rails_helper"

# Signs in through the real Cloudflare Access check, unlike the other admin
# specs, so the audit can record the admin's email.
RSpec.describe "POST /admin/reports/cleanse_exclusions" do
  let!(:enrolment) { create(:user_programme_enrolment) }
  let(:audit) { SupportAudit.find_by(action: "cleanse_exclusion_list") }

  context "when signed in through Cloudflare Access" do
    before do
      cookies[:CF_Authorization] = JWT.encode({email: "admin@example.com"}, nil, "none")
      freeze_time
      post cleanse_exclusions_admin_reports_path
    end

    it "downloads the CSV with the dated file name" do
      expect(response.media_type).to eq("text/csv")
      expect(response.headers["Content-Disposition"]).to include("attachment", "tc_certificate_users_#{Time.current.utc.strftime("%Y%m%d")}.csv")
      expect(response.body).to eq("dynamicsId\n#{enrolment.user.stem_achiever_contact_no}\n")
    end

    it "records the summary of the CSV and who downloaded it in the audits table" do
      expect(audit.audited_changes).to eq(
        "extracted_at" => Time.current.utc.iso8601,
        "users_with_certificate_activity" => 1,
        "rows_in_file" => 1,
        "users_without_contact_ids" => 0,
        "downloaded_by" => "admin@example.com"
      )
    end
  end

  context "when not signed in" do
    before { post cleanse_exclusions_admin_reports_path }

    it "redirects without downloading or auditing anything" do
      expect(response).to redirect_to(root_path)
      expect(audit).to be_nil
    end
  end
end
