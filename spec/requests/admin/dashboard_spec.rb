require "rails_helper"

RSpec.describe Admin::DashboardController, type: :request do
  describe "GET /admin" do
    it "renders the admin dashboard for an admin user" do
      user = create(:user, :confirmed, admin: true)
      sign_in(user)

      get "/admin"

      expect(response).to be_ok
    end

    it "redirects non-admin users to the root page" do
      user = create(:user, :confirmed)
      sign_in(user)

      get "/admin"

      expect(response).to redirect_to(root_url)
      expect(flash[:alert]).to eq("You are not an admin")
    end
  end
end
