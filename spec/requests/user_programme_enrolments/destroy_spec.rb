require "rails_helper"

RSpec.describe UserProgrammeEnrolmentsController do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let(:programme) { create(:cs_accelerator) }
  let!(:enrolment) { create(:user_programme_enrolment, user: user, programme: programme) }
  let!(:other_enrolment) { create(:user_programme_enrolment, user: other_user, programme: programme) }

  describe "GET #confirm_destroy" do
    context "when signed in" do
      before do
        allow_any_instance_of(AuthenticationHelper).to receive(:current_user).and_return(user)
      end

      it "shows the confirmation page without unenrolling" do
        get unenrol_cs_accelerator_certificate_path(enrolment.id)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("You're about to leave <strong>#{ERB::Util.html_escape("the #{programme.certificate_name}")}</strong>")
        expect(response.body).to include(%(action="#{unenrol_cs_accelerator_certificate_path(enrolment.id)}"))
        expect(enrolment.reload.current_state).to eq "enrolled"
      end

      it "redirects to the dashboard with a notice if the user is already unenrolled" do
        enrolment.transition_to(:unenrolled)

        get unenrol_cs_accelerator_certificate_path(enrolment.id)

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:notice]).to eq "You are not enrolled on the #{programme.certificate_name}"
      end

      it "redirects to the dashboard with a notice if the enrolment can't be withdrawn" do
        enrolment.transition_to(:pending)

        get unenrol_cs_accelerator_certificate_path(enrolment.id)

        expect(enrolment.reload.current_state).to eq "pending"
        expect(response).to redirect_to(dashboard_path)
        expect(flash[:notice]).to eq "Your enrolment on the #{programme.certificate_name} can't be withdrawn at this stage"
      end

      it "redirects to the dashboard with a notice for another user's enrolment" do
        get unenrol_cs_accelerator_certificate_path(other_enrolment.id)

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:notice]).to eq "You are not enrolled on the #{programme.certificate_name}"
      end
    end

    context "when signed out" do
      it "redirects to login, returning to the confirmation page afterwards, without unenrolling" do
        get unenrol_cs_accelerator_certificate_path(enrolment.id)

        expect(response).to redirect_to(
          login_path(source_uri: unenrol_cs_accelerator_certificate_url(enrolment.id))
        )
        expect(enrolment.reload.current_state).to eq "enrolled"
      end
    end
  end

  describe "POST #destroy" do
    context "when signed in" do
      before do
        allow_any_instance_of(AuthenticationHelper).to receive(:current_user).and_return(user)
      end

      it "unenrols the user and redirects to the dashboard" do
        post unenrol_cs_accelerator_certificate_path(enrolment.id)

        expect(enrolment.reload.current_state).to eq "unenrolled"
        expect(response).to redirect_to(dashboard_path)
        expect(flash[:notice]).to eq "You have successfully opted out of the #{programme.certificate_name}"
      end

      it "does not unenrol if the enrolment can't be withdrawn" do
        enrolment.transition_to(:pending)

        post unenrol_cs_accelerator_certificate_path(enrolment.id)

        expect(enrolment.reload.current_state).to eq "pending"
        expect(response).to redirect_to(dashboard_path)
      end

      it "leaves another user's enrolment alone and redirects to the dashboard with a notice" do
        post unenrol_cs_accelerator_certificate_path(other_enrolment.id)

        expect(other_enrolment.reload.current_state).to eq "enrolled"
        expect(response).to redirect_to(dashboard_path)
        expect(flash[:notice]).to eq "You are not enrolled on the #{programme.certificate_name}"
      end

      it "redirects to the dashboard with a notice for an unknown enrolment" do
        post unenrol_cs_accelerator_certificate_path("123")

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:notice]).to eq "You are not enrolled on the #{programme.certificate_name}"
      end

      context "with forgery protection on" do
        around do |example|
          ActionController::Base.allow_forgery_protection = true
          example.run
        ensure
          ActionController::Base.allow_forgery_protection = false
        end

        it "rejects a request without an authenticity token" do
          expect do
            post unenrol_cs_accelerator_certificate_path(enrolment.id)
          end.to raise_error(ActionController::InvalidAuthenticityToken)

          expect(enrolment.reload.current_state).to eq "enrolled"
        end
      end
    end

    context "when signed out" do
      it "redirects to login without unenrolling" do
        post unenrol_cs_accelerator_certificate_path(enrolment.id)

        expect(response).to redirect_to(
          login_path(source_uri: unenrol_cs_accelerator_certificate_url(enrolment.id))
        )
        expect(enrolment.reload.current_state).to eq "enrolled"
      end
    end
  end

  describe "unenrolling from each programme" do
    before do
      allow_any_instance_of(AuthenticationHelper).to receive(:current_user).and_return(user)
    end

    {
      primary_certificate: ["the Teach primary computing certificate", :unenrol_primary_certificate_path],
      secondary_certificate: ["the Teach secondary computing certificate", :unenrol_secondary_certificate_path],
      cs_accelerator: ["the KS3 and GCSE subject knowledge certificate", :unenrol_cs_accelerator_certificate_path],
      a_level: ["the A Level subject knowledge certificate", :unenrol_a_level_path],
      i_belong: ["I Belong", :unenrol_i_belong_path]
    }.each do |factory, (name, path_helper)|
      context "for #{factory}" do
        let(:programme) { create(factory) }
        let(:path) { public_send(path_helper, enrolment.id) }

        it "names the programme on the confirmation page" do
          get path

          expect(response.body).to include("You're about to leave <strong>#{name}</strong>")
        end

        it "unenrols the user" do
          post path

          expect(enrolment.reload.current_state).to eq "unenrolled"
          expect(flash[:notice]).to eq "You have successfully opted out of #{name}"
        end
      end
    end

    it "won't unenrol from a programme other than the one in the URL" do
      primary_enrolment = create(:user_programme_enrolment, user: user, programme: create(:primary_certificate))

      post unenrol_cs_accelerator_certificate_path(primary_enrolment.id)

      expect(primary_enrolment.reload.current_state).to eq "enrolled"
      expect(response).to redirect_to(dashboard_path)
      expect(flash[:notice]).to eq "You are not enrolled on the KS3 and GCSE subject knowledge certificate"
    end
  end
end
