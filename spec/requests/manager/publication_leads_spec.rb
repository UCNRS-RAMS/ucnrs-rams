# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Manager publication leads", type: :request do
  let(:reserve) { create(:reserve, leads_enabled: true) }
  let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html, text/html" } }
  let(:fair_station) { ExternalApis::FairStation::FakeClient.new }

  def personnel_at(reserve, reviewer:, role: "Administrator")
    user = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: user, role: role, review_publication_leads: reviewer)
    user
  end

  def project_with_visit(reserve, id:, status: :approved)
    project = create(:project, id: id, title: "Project #{id}", reserve: reserve)
    create(:visit, project: project, reserve: reserve, status: status)
    project
  end

  def lead_status(match_id)
    fair_station.lead(match_id: match_id, reserve_id: reserve.id).status
  end

  describe "GET index" do
    it "lists the leads to review, strongest first" do
      sign_in(personnel_at(reserve, reviewer: true))

      get manager_reserve_publication_leads_path(reserve)

      expect(response).to be_ok
      body = response.body
      expect(body).to include("To review (8)", "Confirmed (0)", "Dismissed (0)")
      expect(body.index("publication_lead_9001")).to be < body.index("publication_lead_9005")
      expect(body).to include("Strong match", "Possible match")
      expect(body).to include("Written by your project PI, Wren Halloway (matched by ORCID)")
      expect(body).to include("View OpenAlex record")
      expect(body).to include("<em>Alpha-gal</em>")
      expect(body).to include(new_manager_reserve_publication_lead_confirmation_path(reserve, 9001, tab: "pending"))
    end

    it "shows the leads without Confirm or Dismiss to personnel who can't review" do
      sign_in(personnel_at(reserve, reviewer: false, role: "View Only"))

      get manager_reserve_publication_leads_path(reserve)

      expect(response).to be_ok
      expect(response.body).to include(I18n.t("manager.publication_leads.read_only"))
      expect(response.body).not_to include(new_manager_reserve_publication_lead_confirmation_path(reserve, 9001, tab: "pending"))
      expect(response.body).not_to include(manager_reserve_publication_lead_dismissal_path(reserve, 9001))
    end

    it "lets a super admin review at any reserve" do
      sign_in(create(:user, :confirmed, admin: true))

      get manager_reserve_publication_leads_path(reserve)

      expect(response.body).to include(new_manager_reserve_publication_lead_confirmation_path(reserve, 9001, tab: "pending"))
    end

    it "is not found when the reserve doesn't have leads turned on" do
      reserve.update!(leads_enabled: false)
      sign_in(personnel_at(reserve, reviewer: true))

      get manager_reserve_publication_leads_path(reserve)

      expect(response).to have_http_status(:not_found)
    end

    it "turns away people who aren't personnel at the reserve" do
      sign_in(personnel_at(create(:reserve, leads_enabled: true), reviewer: true))

      get manager_reserve_publication_leads_path(reserve)

      expect(response).to redirect_to(root_url)
    end

    it "shows a retry message when FAIR Station can't be reached" do
      allow(ExternalApis::FairStation).to receive(:client).and_return(ExternalApis::FairStation::UnavailableClient.new)
      sign_in(personnel_at(reserve, reviewer: true))

      get manager_reserve_publication_leads_path(reserve, status: "confirmed")

      expect(response).to have_http_status(:service_unavailable)
      expect(response.body).to include(CGI.escapeHTML(I18n.t("manager.publication_leads.unavailable")))
      expect(response.body).to include(manager_reserve_publication_leads_path(reserve, status: "confirmed"))
    end

    it "shows a decided lead with who decided it, the project and the note" do
      project = project_with_visit(reserve, id: 90001)
      reviewer = personnel_at(reserve, reviewer: true)
      fair_station.decide(match_id: 9001, reserve_id: reserve.id, status: "confirmed", user: reviewer,
        project_id: project.id, note: "Wren's paper")
      sign_in(reviewer)

      get manager_reserve_publication_leads_path(reserve, status: "confirmed")

      expect(response.body).to include("Confirmed by #{reviewer.full_name}", "Project: Project 90001", "Wren&#39;s paper")
    end
  end

  describe "GET new confirmation" do
    it "preselects the headline evidence's project and lists the other suggestions" do
      project_with_visit(reserve, id: 90001)
      project_with_visit(reserve, id: 90003)
      sign_in(personnel_at(reserve, reviewer: true))

      get new_manager_reserve_publication_lead_confirmation_path(reserve, 9007)

      expect(response).to be_ok
      expect(response.body).to match(/value="90001"[^>]*checked/)
      expect(response.body).to include("#90003 Project 90003")
      expect(response.body).to include("(not in RAMS)")
    end

    it "is refused to personnel who can't review" do
      sign_in(personnel_at(reserve, reviewer: false))

      get new_manager_reserve_publication_lead_confirmation_path(reserve, 9001)

      expect(response).to redirect_to(root_url)
    end
  end

  describe "POST confirmation" do
    it "confirms the lead in FAIR Station, logs it and removes the card" do
      project = project_with_visit(reserve, id: 90001)
      reviewer = personnel_at(reserve, reviewer: true)
      sign_in(reviewer)

      expect {
        post manager_reserve_publication_lead_confirmation_path(reserve, 9001),
          params: { tab: "pending", publication_lead_confirm_form: { project_choice: project.id, note: "Yes" } },
          headers: turbo_stream
      }.to change(Log, :count).by(1)

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include('action="remove" target="publication_lead_9001"')
      expect(response.body).to include("To review (7)", "Confirmed (1)")
      expect(response.body).to include(I18n.t("manager.publication_leads.flash.confirmed"))
      expect(lead_status(9001)).to eq("confirmed")
      log = Log.last
      expect(log).to have_attributes(action: "publication_lead_confirmed", record: reserve, record_about: project, user: reviewer)
      expect(JSON.parse(log.metadata)).to include("match_id" => 9001, "rams_project_id" => 90001, "note" => "Yes")
    end

    it "confirms a lead at the reserve level" do
      sign_in(personnel_at(reserve, reviewer: true))

      post manager_reserve_publication_lead_confirmation_path(reserve, 9005),
        params: { publication_lead_confirm_form: { project_choice: "reserve" } },
        headers: turbo_stream

      expect(response).to be_ok
      expect(Log.last.record_about).to be_nil
    end

    it "links another project at the reserve found by search" do
      other = project_with_visit(reserve, id: 777)
      sign_in(personnel_at(reserve, reviewer: true))

      post manager_reserve_publication_lead_confirmation_path(reserve, 9001),
        params: { publication_lead_confirm_form: { project_choice: "other", other_project_id: other.id } },
        headers: turbo_stream

      expect(response).to be_ok
      expect(Log.last.record_about).to eq(other)
    end

    it "won't link a project without an approved or in-review visit at the reserve" do
      unrelated = project_with_visit(reserve, id: 778, status: :cancelled)
      sign_in(personnel_at(reserve, reviewer: true))

      post manager_reserve_publication_lead_confirmation_path(reserve, 9001),
        params: { publication_lead_confirm_form: { project_choice: "other", other_project_id: unrelated.id } },
        headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_entity)
      expect(lead_status(9001)).to eq("pending")
    end

    it "says who already decided it and refreshes the leads" do
      someone = create(:user, :confirmed, first_name: "Robin", last_name: "Early")
      fair_station.decide(match_id: 9001, reserve_id: reserve.id, status: "dismissed", user: someone)
      sign_in(personnel_at(reserve, reviewer: true))

      post manager_reserve_publication_lead_confirmation_path(reserve, 9001),
        params: { publication_lead_confirm_form: { project_choice: "reserve" } },
        headers: turbo_stream

      expect(response).to have_http_status(:conflict)
      expect(response.body).to include("Already decided by Robin Early.")
      expect(response.body).to include('action="update" target="publication_leads"')
      expect(lead_status(9001)).to eq("dismissed")
    end

    it "saves nothing when FAIR Station can't be reached" do
      allow(ExternalApis::FairStation).to receive(:client).and_return(ExternalApis::FairStation::UnavailableClient.new)
      sign_in(personnel_at(reserve, reviewer: true))

      expect {
        post manager_reserve_publication_lead_confirmation_path(reserve, 9001),
          params: { publication_lead_confirm_form: { project_choice: "reserve" } },
          headers: turbo_stream
      }.not_to change(Log, :count)

      expect(response).to have_http_status(:service_unavailable)
      expect(response.body).to include(I18n.t("manager.publication_leads.flash.unavailable"))
    end

    it "is refused to personnel who can't review" do
      sign_in(personnel_at(reserve, reviewer: false))

      post manager_reserve_publication_lead_confirmation_path(reserve, 9001),
        params: { publication_lead_confirm_form: { project_choice: "reserve" } },
        headers: turbo_stream

      expect(response).to have_http_status(:forbidden)
      expect(lead_status(9001)).to eq("pending")
    end
  end

  describe "dismissing and restoring" do
    it "dismisses straight away, then saves a reason" do
      sign_in(personnel_at(reserve, reviewer: true))

      post manager_reserve_publication_lead_dismissal_path(reserve, 9002), params: { tab: "pending" }, headers: turbo_stream

      expect(response.body).to include('action="replace" target="publication_lead_9002"', "Why?", "Dismissed (1)")
      expect(lead_status(9002)).to eq("dismissed")

      patch manager_reserve_publication_lead_dismissal_path(reserve, 9002),
        params: { dismiss_reason: "duplicate", tab: "pending" }, headers: turbo_stream

      expect(response.body).to include("Dismissed: Duplicate.")
      expect(Log.order(:id).pluck(:action)).to eq(%w[publication_lead_dismissed publication_lead_dismiss_reason_updated])
    end

    it "saves Other with a note" do
      sign_in(personnel_at(reserve, reviewer: true))
      post manager_reserve_publication_lead_dismissal_path(reserve, 9002), headers: turbo_stream

      patch manager_reserve_publication_lead_dismissal_path(reserve, 9002),
        params: { dismiss_reason: "other", note: "A blog post" }, headers: turbo_stream

      decision = fair_station.lead(match_id: 9002, reserve_id: reserve.id).decision
      expect(decision).to have_attributes(dismiss_reason: "other", note: "A blog post")
    end

    it "puts the card back on Undo" do
      sign_in(personnel_at(reserve, reviewer: true))
      post manager_reserve_publication_lead_dismissal_path(reserve, 9002), headers: turbo_stream

      post manager_reserve_publication_lead_restoration_path(reserve, 9002), params: { tab: "pending" }, headers: turbo_stream

      expect(response.body).to include('action="replace" target="publication_lead_9002"', "To review (8)")
      expect(response.body).to include(manager_reserve_publication_lead_dismissal_path(reserve, 9002))
      expect(lead_status(9002)).to eq("pending")
      expect(Log.last.action).to eq("publication_lead_restored")
    end

    it "restores from the Dismissed tab" do
      sign_in(personnel_at(reserve, reviewer: true))
      post manager_reserve_publication_lead_dismissal_path(reserve, 9002), headers: turbo_stream

      post manager_reserve_publication_lead_restoration_path(reserve, 9002), params: { tab: "dismissed" }, headers: turbo_stream

      expect(response.body).to include('action="remove" target="publication_lead_9002"')
      expect(response.body).to include(I18n.t("manager.publication_leads.flash.restored"))
      expect(response.body).to include(I18n.t("manager.publication_leads.empty.dismissed"))
    end

    it "won't let personnel who can't review dismiss" do
      sign_in(personnel_at(reserve, reviewer: false))

      post manager_reserve_publication_lead_dismissal_path(reserve, 9002), headers: turbo_stream

      expect(response).to have_http_status(:forbidden)
      expect(lead_status(9002)).to eq("pending")
    end
  end

  describe "GET project_options" do
    it "finds projects with an approved or in-review visit at the reserve" do
      project_with_visit(reserve, id: 801)
      project_with_visit(reserve, id: 802, status: :in_review)
      project_with_visit(reserve, id: 803, status: :incomplete)
      project_with_visit(create(:reserve), id: 804)
      sign_in(personnel_at(reserve, reviewer: true))

      get project_options_manager_reserve_publication_leads_path(reserve, q: "Project 80")

      expect(response.body).to include("#801 Project 801", "#802 Project 802")
      expect(response.body).not_to include("Project 803", "Project 804")
    end
  end
end
