require "rails_helper"

RSpec.describe AuthenticationHelper, type: :helper do
  describe "#current_user" do
    let(:user) { create(:user) }

    it "returns the signed-in user" do
      session[:user_id] = user.id

      expect(helper.current_user).to eq(user)
      expect(session[:user_id]).to eq(user.id)
    end

    it "returns the signed-in user when forgotten is NULL" do
      user.update_column(:forgotten, nil)
      session[:user_id] = user.id

      expect(helper.current_user).to eq(user)
      expect(session[:user_id]).to eq(user.id)
    end

    it "returns nil when no one is signed in" do
      expect(helper.current_user).to be_nil
    end

    context "when the user is forgotten" do
      before do
        user.update_column(:forgotten, true)
        session[:user_id] = user.id
      end

      it "returns nil" do
        expect(helper.current_user).to be_nil
      end

      it "clears the user from the session" do
        helper.current_user

        expect(session[:user_id]).to be_nil
      end
    end

    context "when the session points to a user that no longer exists" do
      before { session[:user_id] = 0 }

      it "returns nil and clears the session" do
        expect(helper.current_user).to be_nil
        expect(session[:user_id]).to be_nil
      end
    end

    it "only looks the user up once per request when no one is signed in" do
      allow(User).to receive(:find_by).and_call_original

      2.times { helper.current_user }

      expect(User).to have_received(:find_by).once
    end
  end
end
