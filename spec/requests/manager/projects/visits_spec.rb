require "rails_helper"

RSpec.describe Manager::Projects::VisitsController, type: :request do
  describe "GET /manager/reserves/:reserve_id/projects/:project_id/visits" do
    it "links the reserve's own visit to the full visit page" do
      reserve = create(:reserve)
      project = create(:project, reserve: reserve)
      visit = create(:visit, reserve: reserve, project: project)
      manager = create(:user, :confirmed)
      create(:reserve_personnel, user: manager, reserve: reserve)
      sign_in(manager)

      get "/manager/reserves/#{reserve.id}/projects/#{project.id}/visits"

      page = Capybara.string(response.body)
      expect(page).to have_css("a[href='/manager/reserves/#{reserve.id}/visits/#{visit.id}']")
    end

    it "links another reserve's visit to the read-only summary" do
      reserve = create(:reserve)
      other_reserve = create(:reserve)
      project = create(:project, reserve: reserve)
      visit = create(:visit, reserve: other_reserve, project: project)
      manager = create(:user, :confirmed)
      create(:reserve_personnel, user: manager, reserve: reserve)
      sign_in(manager)

      get "/manager/reserves/#{reserve.id}/projects/#{project.id}/visits"

      page = Capybara.string(response.body)
      expect(page).to have_css(
        "a[href='/manager/reserves/#{reserve.id}/projects/#{project.id}/visits/#{visit.id}']",
      )
      expect(page).to have_no_css("a[href^='/manager/reserves/#{other_reserve.id}/visits/#{visit.id}']")
    end
  end

  describe "GET /manager/reserves/:reserve_id/projects/:project_id/visits/:id" do
    it "shows the summary of another reserve's visit without links into it" do
      reserve = create(:reserve)
      other_reserve = create(:reserve, name: "Other Reserve")
      project = create(:project, reserve: reserve)
      visit = create(:visit, reserve: other_reserve, project: project, purpose_of_visit: "Count the owls")
      manager = create(:user, :confirmed)
      create(:reserve_personnel, user: manager, reserve: reserve)
      sign_in(manager)

      get "/manager/reserves/#{reserve.id}/projects/#{project.id}/visits/#{visit.id}"

      expect(response).to be_ok
      page = Capybara.string(response.body)
      expect(page).to have_css(".visit-summary-box", text: "Count the owls")
      expect(page).to have_text("This visit is managed by Other Reserve.")
      expect(page).to have_no_css("a[href*='/visits/#{visit.id}/']")
      expect(page).to have_no_css("turbo-frame#visit-details")
    end

    it "is not found when the visit is not on the project in the URL" do
      reserve = create(:reserve)
      project = create(:project, reserve: reserve)
      other_project = create(:project, reserve: reserve)
      visit = create(:visit, reserve: reserve, project: other_project)
      manager = create(:user, :confirmed)
      create(:reserve_personnel, user: manager, reserve: reserve)
      sign_in(manager)

      get "/manager/reserves/#{reserve.id}/projects/#{project.id}/visits/#{visit.id}"

      expect(response).to have_http_status(:not_found)
    end

    it "denies someone who does not manage the reserve in the URL" do
      reserve = create(:reserve)
      project = create(:project, reserve: reserve)
      visit = create(:visit, reserve: create(:reserve), project: project)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: create(:reserve))
      sign_in(user)

      get "/manager/reserves/#{reserve.id}/projects/#{project.id}/visits/#{visit.id}"

      expect(response).to redirect_to(root_url)
    end
  end
end
