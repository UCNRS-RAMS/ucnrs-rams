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

  def card(match_id)
    Nokogiri::HTML(response.body).at_css("#publication_lead_#{match_id}")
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
      expect(card(9001).at_css(".lead-card-reason").text.squish)
        .to match(/Written by your project PI, Wren Halloway.* \(matched by ORCID\)/)
      expect(body).to include("View OpenAlex record")
      expect(body).to include("<em>Alpha-gal</em>")
      expect(body).to include(new_manager_reserve_publication_lead_confirmation_path(reserve, 9001, tab: "pending"))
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

  describe "GET new confirmation" do
    it "preselects the headline evidence's project and lists the other suggestions" do
      project_with_visit(reserve, id: 90001)
      project_with_visit(reserve, id: 90003)
      sign_in(personnel_at(reserve, reviewer: true))

      get new_manager_reserve_publication_lead_confirmation_path(reserve, 9007)

      expect(response).to be_ok
      expect(response.body).to match(/value="90001"[^>]*checked/)
      expect(response.body).to include("#90003 Project 90003")
    end

    it "doesn't offer a suggested project with no visit at this reserve" do
      project_with_visit(reserve, id: 90001)
      project_with_visit(create(:reserve), id: 90003)
      sign_in(personnel_at(reserve, reviewer: true))

      get new_manager_reserve_publication_lead_confirmation_path(reserve, 9007)

      expect(response.body).to include("#90001 Project 90001")
      expect(response.body).not_to include("Project 90003")
    end

    it "links the publication and each suggested project in a new tab" do
      project = project_with_visit(reserve, id: 90001)
      sign_in(personnel_at(reserve, reviewer: true))

      get new_manager_reserve_publication_lead_confirmation_path(reserve, 9001)

      modal = Nokogiri::HTML(response.body)
      title = modal.at_css(".publication-lead-confirm-title a")
      expect(title.text).to start_with("Alpha-gal sensitization")
      expect(title.to_h).to include("href" => "https://doi.org/10.5555/fake.jca.2025.0001", "target" => "_blank")
      expect(modal.at_css(".publication-lead-confirm-doi").text).to eq("doi: 10.5555/fake.jca.2025.0001")
      view = modal.at_css(".publication-lead-modal-choice a")
      expect(view.to_h).to include("href" => manager_reserve_project_path(reserve, project), "target" => "_blank")
    end

    it "asks only for the project, with no note" do
      sign_in(personnel_at(reserve, reviewer: true))

      get new_manager_reserve_publication_lead_confirmation_path(reserve, 9001)

      modal = Nokogiri::HTML(response.body)
      expect(modal.at_css("input[type=radio]")).to be_present
      expect(modal.at_css("textarea")).to be_nil
    end

    it "says why linking a project matters, before the project choices" do
      sign_in(personnel_at(reserve, reviewer: true))

      get new_manager_reserve_publication_lead_confirmation_path(reserve, 9001)

      help = Nokogiri::HTML(response.body).at_xpath(
        "//p[contains(., 'Linking to a project helps demonstrate')]/following::fieldset",
      )
      expect(help).to be_present
    end

    it "links the OpenAlex record when the publication has no DOI" do
      sign_in(personnel_at(reserve, reviewer: true))

      get new_manager_reserve_publication_lead_confirmation_path(reserve, 9002)

      output = Nokogiri::HTML(response.body).at_css(".publication-lead-confirm-output")
      expect(output.css(".publication-lead-confirm-title a")).to be_empty
      expect(output.at_css(".publication-lead-confirm-doi a")["href"]).to eq("https://openalex.org/W0000009002")
    end

    it "starts at reserve-level when the lead matches the reserve but no project record" do
      sign_in(personnel_at(reserve, reviewer: true))

      get new_manager_reserve_publication_lead_confirmation_path(reserve, 9005)

      expect(response.body).to match(/value="reserve"[^>]*checked/)
      expect(response.body).not_to include("suggested by FAIR Station")
      expect(response.body).to include("isn&#39;t tied to a project in RAMS")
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
          params: { tab: "pending", publication_lead_confirm_form: { project_choice: project.id } },
          headers: turbo_stream
      }.to change(Log, :count).by(1)

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include('action="remove" target="publication_lead_9001"')
      expect(response.body).to include("To review (7)", "Confirmed (1)")
      expect(response.body).to include(I18n.t("manager.publication_leads.flash.confirmed"))
      expect(lead_status(9001)).to eq("confirmed")
      log = Log.last
      expect(log).to have_attributes(action: "publication_lead_confirmed", record: reserve, record_about: project, user: reviewer)
      expect(JSON.parse(log.metadata)).to include("match_id" => 9001, "rams_project_id" => 90001)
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

    it "still links the project on a card put back by Undo" do
      project = project_with_visit(reserve, id: 90001)
      sign_in(personnel_at(reserve, reviewer: true))
      post manager_reserve_publication_lead_dismissal_path(reserve, 9001), headers: turbo_stream

      post manager_reserve_publication_lead_restoration_path(reserve, 9001), params: { tab: "pending" }, headers: turbo_stream

      expect(response.body).to include(manager_reserve_project_path(reserve, project))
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

    it "finds the project from the URL of any of its RAMS pages" do
      project = project_with_visit(reserve, id: 801)
      project_with_visit(reserve, id: 802)
      sign_in(personnel_at(reserve, reviewer: true))

      [
        manager_reserve_project_url(reserve, project),
        "#{manager_reserve_project_summary_url(reserve, project)}?tab=1#top",
        " #{project_url(project)} "
      ].each do |url|
        get project_options_manager_reserve_publication_leads_path(reserve, q: url)

        expect(Nokogiri::HTML(response.body).css("li").map(&:text)).to eq([ "#801 Project 801" ])
      end
    end

    it "finds a project by its number, but not from a number inside other words" do
      project_with_visit(reserve, id: 801)
      sign_in(personnel_at(reserve, reviewer: true))

      get project_options_manager_reserve_publication_leads_path(reserve, q: "#801")
      expect(Nokogiri::HTML(response.body).css("li").map(&:text)).to eq([ "#801 Project 801" ])

      get project_options_manager_reserve_publication_leads_path(reserve, q: "801 survey")
      expect(response.body).to include("No matching projects")
    end

    it "doesn't find a project from its URL when it isn't at the reserve" do
      elsewhere = project_with_visit(create(:reserve), id: 804)
      sign_in(personnel_at(reserve, reviewer: true))

      get project_options_manager_reserve_publication_leads_path(reserve, q: project_url(elsewhere))

      expect(response.body).to include("No matching projects")
      expect(response.body).not_to include("Project 804")
    end
  end
end
