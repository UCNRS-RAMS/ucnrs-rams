require "rails_helper"

RSpec.describe Manager::Visits::ProjectMovesController, type: :request do
  describe "GET /manager/reserves/:reserve_id/visits/:visit_id/project_move/edit" do
    it "renders the project id form for a manager of the reserve" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: reserve)
      project = create(:project, title: "Owl Survey")
      visit = create(:visit, reserve: reserve, project: project)
      sign_in(user)

      get "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move/edit",
        headers: { "Turbo-Frame" => "visit-details" }

      page = Capybara.string(response.body)
      expect(response).to be_ok
      expect(page).to have_css("turbo-frame#visit-details form#visit-project-move input[name='project_id']")
      expect(page).to have_css("table.projects-table tr#project_#{project.id} td", text: project.id.to_s, exact_text: true)
      expect(page).to have_css("table.projects-table tr#project_#{project.id}", text: "Owl Survey")
    end

    it "refuses a user who does not manage the reserve" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: create(:reserve))
      visit = create(:visit, reserve: reserve)
      sign_in(user)

      get "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move/edit",
        headers: { "Turbo-Frame" => "visit-details" }

      expect(response).to have_http_status(:forbidden)
      expect(Capybara.string(response.body)).to have_no_css("form#visit-project-move")
    end

    it "refuses a visit that belongs to another reserve" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: reserve)
      visit = create(:visit, reserve: create(:reserve))
      sign_in(user)

      get "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move/edit",
        headers: { "Turbo-Frame" => "visit-details" }

      expect(response).to have_http_status(:forbidden)
      expect(Capybara.string(response.body)).to have_no_css("form#visit-project-move")
    end
  end

  describe "GET /manager/reserves/:reserve_id/visits/:visit_id/project_move/confirm" do
    it "shows the origin project, the visit and the destination project in the modal" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: reserve)
      from_project = create(:project, title: "Owl Survey", project_type: "Research")
      to_project = create(:project, title: "Bat Survey", project_type: "Research")
      visit = create(:visit, reserve: reserve, project: from_project)
      sign_in(user)

      get "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move/confirm",
        params: { project_id: to_project.id },
        headers: { "Turbo-Frame" => "modal-content" }

      page = Capybara.string(response.body)
      expect(response).to be_ok
      expect(page).to have_css("turbo-frame#modal-content", text: "##{visit.id} at #{reserve.name}")
      expect(page).to have_css("tr", text: "From project ##{from_project.id} Owl Survey", normalize_ws: true)
      expect(page).to have_css("tr", text: "To project ##{to_project.id} Bat Survey", normalize_ws: true)
      expect(page).to have_button("Move visit")
      expect(visit.reload.project).to eq(from_project)
    end

    it "lists visitors who are not on the destination project's team" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: reserve)
      to_project = create(:project, project_type: "Research")
      visit = create(:visit, reserve: reserve, project: create(:project, project_type: "Research"))
      outsider = create(:user, first_name: "Ada", last_name: "Outsider")
      member = create(:user, first_name: "Tom", last_name: "Member")
      create(:project_team_membership, project: to_project, user: member)
      create(:user_visit, visit: visit, user: outsider)
      create(:user_visit, visit: visit, user: member)
      sign_in(user)

      get "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move/confirm",
        params: { project_id: to_project.id },
        headers: { "Turbo-Frame" => "modal-content" }

      page = Capybara.string(response.body)
      expect(page).to have_css(".warning li", text: outsider.full_name)
      expect(page).to have_no_css(".warning li", text: member.full_name)
    end

    it "explains why a project of another type cannot be used and offers no move button" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: reserve)
      to_project = create(:project, project_type: "Meeting")
      visit = create(:visit, reserve: reserve, project: create(:project, project_type: "Research"))
      sign_in(user)

      get "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move/confirm",
        params: { project_id: to_project.id },
        headers: { "Turbo-Frame" => "modal-content" }

      page = Capybara.string(response.body)
      expect(page).to have_css(".alert", text: "This is a Meeting or Conference project.")
      expect(page).to have_no_button("Move visit")
    end
  end

  describe "PATCH /manager/reserves/:reserve_id/visits/:visit_id/project_move" do
    it "moves the visit and returns to the visit page" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: reserve)
      to_project = create(:project, title: "Bat Survey", project_type: "Research")
      visit = create(:visit, reserve: reserve, project: create(:project, project_type: "Research"))
      sign_in(user)

      patch "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move",
        params: { project_id: to_project.id }

      expect(response).to redirect_to("/manager/reserves/#{reserve.id}/visits/#{visit.id}?selected_tab=project_move")
      expect(flash[:notice]).to eq("Visit ##{visit.id} was moved to Bat Survey.")
      expect(visit.reload.project).to eq(to_project)
      expect(to_project.logs.sole.user).to eq(user)
    end

    it "keeps the visit on its project when the destination has another type" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: reserve)
      from_project = create(:project, project_type: "Research")
      to_project = create(:project, project_type: "Meeting")
      visit = create(:visit, reserve: reserve, project: from_project)
      sign_in(user)

      patch "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move",
        params: { project_id: to_project.id }

      expect(response).to redirect_to("/manager/reserves/#{reserve.id}/visits/#{visit.id}?selected_tab=project_move")
      expect(flash[:alert]).to start_with("This is a Meeting or Conference project.")
      expect(visit.reload.project).to eq(from_project)
    end

    it "does not move a visit that belongs to another reserve" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      create(:reserve_personnel, user: user, reserve: reserve)
      from_project = create(:project, project_type: "Research")
      to_project = create(:project, project_type: "Research")
      visit = create(:visit, reserve: create(:reserve), project: from_project)
      sign_in(user)

      patch "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move",
        params: { project_id: to_project.id }

      expect(visit.reload.project).to eq(from_project)
    end

    it "does not move a visit for a user who does not manage the reserve" do
      reserve = create(:reserve)
      user = create(:user, :confirmed)
      from_project = create(:project, project_type: "Research")
      to_project = create(:project, project_type: "Research")
      visit = create(:visit, reserve: reserve, project: from_project)
      sign_in(user)

      patch "/manager/reserves/#{reserve.id}/visits/#{visit.id}/project_move",
        params: { project_id: to_project.id }

      expect(visit.reload.project).to eq(from_project)
    end
  end
end
