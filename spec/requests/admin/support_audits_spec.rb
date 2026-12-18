require "rails_helper"

RSpec.describe "Admin::SupportAuditsController" do
  let(:support_audit) { create(:support_audit) }

  before do
    allow_any_instance_of(Admin::ApplicationController).to receive(:authenticate_admin).and_return("user@example.com")
  end

  describe "GET #index" do
    before do
      get admin_support_audits_path
    end

    it "should render correct template" do
      expect(response).to render_template("index")
    end
  end

  describe "GET #show" do
    before do
      get admin_support_audit_path(support_audit)
    end

    it "should render correct template" do
      expect(response).to render_template("show")
    end
  end

  describe "GET #show for audited changes" do
    def change_shown(audit)
      get admin_support_audit_path(audit)
      Nokogiri::HTML(response.body).css("dd.attribute-data--reduce-margin")[1].text
    end

    it "shows an update as old => new" do
      audit = SupportAudit.create!(action: "update", audited_changes: {first_name: ["Old", "New"]})
      expect(change_shown(audit)).to eq("Old => New")
    end

    it "shows a single value, such as a destroyed record's or a report summary's, as it is" do
      audit = SupportAudit.create!(action: "cleanse_exclusion_list", audited_changes: {rows_in_file: 5})
      expect(change_shown(audit)).to eq("5")
    end

    it "shows a nil value as nil" do
      audit = SupportAudit.create!(action: "cleanse_exclusion_list", audited_changes: {downloaded_by: nil})
      expect(change_shown(audit)).to eq("nil")
    end

    it "shows nil on either side of an update as nil" do
      audit = SupportAudit.create!(action: "update", audited_changes: {teacher_reference_number: [nil, "123"]})
      expect(change_shown(audit)).to eq("nil => 123")
    end

    it "shows a hash value as it is, not as a change" do
      audit = SupportAudit.create!(action: "update", audited_changes: {settings: {"a" => 1}})
      expect(change_shown(audit)).to eq({"a" => 1}.to_s)
    end
  end

  describe "PUT #update" do
    before do
      put admin_support_audit_path(support_audit, params: {
        support_audit: {name: "test"}
      })
    end

    it "should redirect to the show page" do
      expect(response).to redirect_to(admin_users_path)
    end
  end
end
