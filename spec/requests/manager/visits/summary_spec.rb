require "rails_helper"

RSpec.describe Manager::Visits::SummaryController, type: :request do
  describe "GET /manager/reserves/:reserve_id/visits/:visit_id/summary/edit" do
    let(:reserve) { create(:reserve) }
    let(:user) { create(:user, :confirmed) }

    before do
      create(:reserve_personnel, user: user, reserve: reserve)
      sign_in(user)
    end

    it "warns about a legacy visit with mixed child statuses below the status options" do
      visit = create(:visit, reserve: reserve, created_at: Time.zone.local(2024, 6, 3))
      create(:user_visit, visit: visit, status: "approved")
      create(:user_visit, visit: visit, status: "cancelled")

      get "/manager/reserves/#{reserve.id}/visits/#{visit.id}/summary/edit"

      page = Capybara.string(response.body)
      expect(response).to be_ok
      expect(page).to have_css(
        ".visit-summary-edit .status-bar + .legacy-status-notice",
        text: "before May 30, 2025"
      )
    end

    it "shows no warning for a current visit" do
      visit = create(:visit, reserve: reserve)

      get "/manager/reserves/#{reserve.id}/visits/#{visit.id}/summary/edit"

      page = Capybara.string(response.body)
      expect(response).to be_ok
      expect(page).to have_css(".visit-summary-edit .status-bar")
      expect(page).to have_no_css(".legacy-status-notice")
    end
  end
end
