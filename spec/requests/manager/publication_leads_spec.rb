# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Manager publication leads", type: :request do
  let(:reserve) { create(:reserve, leads_enabled: true) }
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

  def card(match_id)
    Nokogiri::HTML(response.body).at_css("#publication_lead_#{match_id}")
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
      expect(card(9001).at_css(".lead-card-reason").text.squish)
        .to match(/Written by your project PI, Wren Halloway.* \(matched by ORCID\)/)
      expect(body).to include("View OpenAlex record")
      expect(body).to include("<em>Alpha-gal</em>")
    end

    it "links to ORCID beside the name, in the author line and the evidence but not the headline reason" do
      sign_in(personnel_at(reserve, reviewer: true))

      get manager_reserve_publication_leads_path(reserve)

      authors = card(9003).at_css(".lead-card-authors")
      evidence = card(9003).at_css(".lead-evidence-people li:contains('Marisol Thackeray')")
      [ authors, evidence ].each do |people|
        link = people.at_css("a")
        expect(link["href"]).to eq("https://orcid.org/0000-0000-0000-0004")
        expect(link.text).to eq("ORCID record for Marisol Thackeray (opens in a new tab)")
        expect(people.text.squish)
          .to start_with("Marisol Thackeray (ORCID record for Marisol Thackeray (opens in a new tab))")
      end
      expect(card(9004).at_css(".lead-card-authors").text.squish).to match(/Tobias Lindqvist-Mora(,|\z)/)

      reason = card(9003).at_css(".lead-card-reason")
      expect(reason.text.squish)
        .to eq("Two or more authors are on your project team: Marisol Thackeray and Desmond Okafor-Reyes")
      expect(reason.css("a")).to be_empty
    end

    it "says when FAIR Station first found the lead with the evidence, not beside the projects" do
      project_with_visit(reserve, id: 90001)
      sign_in(personnel_at(reserve, reviewer: true))

      get manager_reserve_publication_leads_path(reserve)

      expect(card(9001).at_css(".lead-evidence").text).to include("First found by FAIR Station on")
      expect(card(9001).at_css(".lead-card-meta").text).not_to include("found")
    end

    it "names and links every suggested project" do
      projects = [ 90002, 90003 ].map { |id| project_with_visit(reserve, id: id) }
      sign_in(personnel_at(reserve, reviewer: true))

      get manager_reserve_publication_leads_path(reserve)

      paths = projects.map { |project| manager_reserve_project_path(reserve, project) }
      line = card(9003).at_css(".lead-card-meta")
      expect(line.text.squish).to match(/Possible RAMS projects: Diet reconstruction from Sasquatch scat.*; Lone star tick surveillance/)
      expect(line.css("a").map { |link| link["href"] }).to eq(paths)
      expect(card(9003).css(".lead-evidence-project a").map { |link| link["href"] }).to match_array(paths)
    end

    it "says when a lead matches the reserve but no project record" do
      sign_in(personnel_at(reserve, reviewer: true))

      get manager_reserve_publication_leads_path(reserve)

      expect(card(9005).at_css(".lead-card-reason").text).to include("Quail Ridge Reserve is named in this work")
      expect(card(9005).at_css(".lead-card-meta").text).to include("Matched to the reserve, but not to a project record")
    end

    it "leaves out a suggested project that RAMS no longer has" do
      project_with_visit(reserve, id: 90002)
      sign_in(personnel_at(reserve, reviewer: true))

      get manager_reserve_publication_leads_path(reserve)

      expect(card(9003).at_css(".lead-card-meta").text.squish).to start_with("Possible RAMS project: Diet reconstruction")
      expect(card(9003).text).not_to include("Lone star tick surveillance")
    end

    it "leaves out a suggested project with no visit at this reserve" do
      project_with_visit(reserve, id: 90002)
      project_with_visit(create(:reserve), id: 90003)
      sign_in(personnel_at(reserve, reviewer: true))

      get manager_reserve_publication_leads_path(reserve)

      expect(card(9003).at_css(".lead-card-meta").text.squish).to start_with("Possible RAMS project: Diet reconstruction")
      expect(card(9003).text).not_to include("Project 90003")
    end

    it "shows the leads to any personnel at the reserve, and to super admins" do
      [ personnel_at(reserve, reviewer: false, role: "View Only"), create(:user, :confirmed, admin: true) ].each do |user|
        sign_in(user)

        get manager_reserve_publication_leads_path(reserve)

        expect(response.body).to include("To review (8)")
      end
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

    it "shows a confirmed lead with who confirmed it and the project" do
      project = project_with_visit(reserve, id: 90001)
      reviewer = personnel_at(reserve, reviewer: true)
      fair_station.decide(match_id: 9001, reserve_id: reserve.id, status: "confirmed", user: reviewer,
        project_id: project.id)
      sign_in(reviewer)

      get manager_reserve_publication_leads_path(reserve, status: "confirmed")

      expect(response.body).to include("Confirmed by #{reviewer.full_name}")
      decided = card(9001).at_css(".lead-card-decided")
      expect(decided.text.squish).to include("Project: Project 90001")
      expect(decided.at_css("a")["href"]).to eq(manager_reserve_project_path(reserve, project))
    end

    it "says when the confirmed project is no longer at the reserve" do
      reviewer = personnel_at(reserve, reviewer: true)
      fair_station.decide(match_id: 9001, reserve_id: reserve.id, status: "confirmed", user: reviewer,
        project_id: 12345)
      sign_in(reviewer)

      get manager_reserve_publication_leads_path(reserve, status: "confirmed")

      decided = card(9001).at_css(".lead-card-decided")
      expect(decided.text.squish).to end_with("· Project #12345 (no longer at this reserve)")
      expect(decided.css("a")).to be_empty
    end

    it "shows a dismissed lead with who dismissed it and why" do
      reviewer = personnel_at(reserve, reviewer: true)
      fair_station.decide(match_id: 9002, reserve_id: reserve.id, status: "dismissed", user: reviewer,
        dismiss_reason: "duplicate")
      sign_in(reviewer)

      get manager_reserve_publication_leads_path(reserve, status: "dismissed")

      expect(card(9002).at_css(".lead-card-decided").text.squish)
        .to match(/\ADismissed by #{Regexp.escape(reviewer.full_name)} on .+ · Duplicate\z/)
    end

    it "shows the note on a lead dismissed for another reason" do
      reviewer = personnel_at(reserve, reviewer: true)
      fair_station.decide(match_id: 9002, reserve_id: reserve.id, status: "dismissed", user: reviewer,
        dismiss_reason: "other", note: "A blog post")
      sign_in(reviewer)

      get manager_reserve_publication_leads_path(reserve, status: "dismissed")

      expect(card(9002).at_css(".lead-card-note").text).to eq("A blog post")
    end
  end
end
