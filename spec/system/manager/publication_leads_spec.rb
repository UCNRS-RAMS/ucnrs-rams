# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Reviewing FAIR Station publication leads on Part 5", js: true do
  it "confirms, dismisses with a reason and undoes, from the leads list" do
    reserve = create(:reserve, name: "Quail Ridge Reserve", leads_enabled: true)
    reviewer = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: reviewer, role: "Administrator", review_publication_leads: true)
    project = create(:project, id: 90001, title: "Tick-borne allergy dynamics", reserve: reserve)
    create(:visit, project: project, reserve: reserve, status: :approved)
    sign_in(reviewer)

    visit report_part_5_manager_reserve_report_path(reserve, 2027)

    expect(page).to have_link("To review (8)")
    within("#publication_lead_9001") do
      expect(page).to have_css(".lead-badge--strong", text: /strong match/i)
      find("summary", text: "Show evidence").click
      expect(page).to have_text("Source: FAIR Station Matching")
    end
    expect(page).to be_axe_clean.within(".report")

    within("#publication_lead_9001") { click_link "Confirm" }
    within("#modal") do
      expect(page).to have_checked_field("#90001 Tick-borne allergy dynamics")
      expect(page).to be_axe_clean.within("#modal")
      click_button "Confirm"
    end

    expect(page).to have_text("Confirmed. FAIR Station will add it to Zotero.")
    expect(page).to have_link("Confirmed (1)")
    expect(page).to have_no_css("#publication_lead_9001")

    within("#publication_lead_9002") { click_button "Dismiss" }
    within("#publication_lead_9002") do
      expect(page).to have_text("Why?")
      click_button "Duplicate"
    end
    expect(page).to have_text("Dismissed: Duplicate.")
    expect(page).to have_link("Dismissed (1)")
    expect(page).to be_axe_clean.within(".report")

    within("#publication_lead_9002") { click_button "Undo" }
    within("#publication_lead_9002") { expect(page).to have_button("Dismiss") }
    expect(page).to have_link("To review (7)")

    click_link "Confirmed (1)"
    expect(page).to have_text("Confirmed by #{reviewer.full_name}")
  end

  it "signs Part 5 off for UCOP on its own, for the year shown, and undoes it, staying at the strip" do
    reserve = create(:reserve, leads_enabled: true)
    administrator = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: administrator, role: "Administrator")
    sign_in(administrator)

    visit report_part_5_manager_reserve_report_path(reserve, 2027)
    expect(page).to have_css(".lead-card", count: 8)

    within(".ucop-sign-off") { click_button "Mark Part 5 ready for UCOP" }
    expect(page).to have_css(".ucop-sign-off-badge", text: "Ready for UCOP")
    expect(page).to have_css(".lead-card", count: 8)
    expect(sign_off_in_view?).to be(true)
    expect(page).to be_axe_clean.within(".report")

    within(".ucop-sign-off") do
      click_button "2026-2027"
      click_link "2025-2026"
    end
    expect(page).to have_css(".ucop-sign-off-badge", text: "Not ready yet")
    expect(page).to have_current_path(report_part_5_manager_reserve_report_path(reserve, 2026))
    expect(page).to have_css(".lead-card", count: 8)
    expect(sign_off_in_view?).to be(true)

    within(".ucop-sign-off") do
      click_button "2025-2026"
      click_link "2026-2027"
    end
    within(".ucop-sign-off") { click_button "Mark as not ready" }
    expect(page).to have_css(".ucop-sign-off-badge", text: "Not ready yet")
    expect(sign_off_in_view?).to be(true)
    expect(AnnualReport.find_by!(reserve: reserve, fiscal_year_ending: 2027).part_5_approved).to be(false)
  end

  def sign_off_in_view?
    page.evaluate_script(<<~JS)
      (() => {
        const { top } = document.querySelector(".ucop-sign-off").getBoundingClientRect()
        return top >= 0 && top < window.innerHeight
      })()
    JS
  end

  it "shows the leads read-only to personnel who can't review" do
    reserve = create(:reserve, leads_enabled: true)
    viewer = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: viewer, role: "View Only", review_publication_leads: false)
    sign_in(viewer)

    visit report_part_5_manager_reserve_report_path(reserve, 2027)

    expect(page).to have_text(I18n.t("manager.publication_leads.read_only"))
    expect(page).to have_css(".lead-card", count: 8)
    expect(page).to have_no_button("Dismiss")
    expect(page).to have_no_link("Confirm", exact: true)
  end

  it "links a lead to the project whose URL is pasted into the search" do
    reserve = create(:reserve, leads_enabled: true)
    project = create(:project, title: "Acorn woodpecker granary census")
    create(:visit, project: project, reserve: reserve, status: :approved)
    reviewer = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: reviewer, role: "Administrator", review_publication_leads: true)
    sign_in(reviewer)

    visit report_part_5_manager_reserve_report_path(reserve, 2027)
    within("#publication_lead_9002") { click_link "Confirm" }
    within("#modal") do
      expect(page).to have_text("Link to another RAMS project at this reserve")
      search = find_field("Search by project title, number or URL")
      url = manager_reserve_project_url(reserve, project)
      search.set(url)
      expect(page).to have_checked_field("Another project")
      expect(page).to have_css("[role=option]", text: project.title)
      click_button "Confirm"
      expect(page).to have_text("pick a project from the search results")
      expect(page).to have_field("Search by project title, number or URL", with: url)

      find_field("Search by project title, number or URL").set("#{url} ")
      find("[role=option]", text: project.title).click
      click_button "Confirm"
    end

    click_link "Confirmed (1)"
    expect(page).to have_link(project.title)
  end

  it "reviews only the types an Administrator chose in Reserve Info" do
    reserve = create(:reserve, leads_enabled: true)
    administrator = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: administrator, role: "Administrator")
    sign_in(administrator)

    visit report_part_5_manager_reserve_report_path(reserve, 2027)
    expect(page).to have_css(".lead-card", count: 8)

    click_link "Reserve info"
    within(".reserve-info-menu") { click_link "Publications" }
    expect(page).to have_checked_field("Datasets")
    expect(page).to be_axe_clean.within(".reserve-info")
    [ "Datasets", "Reports", "Software", "Everything else" ].each { |type| uncheck type }
    click_button "Save Changes"

    expect(page).to have_text("Saved the types to review.")
    expect(page).to have_unchecked_field("Datasets")
    expect(page).to have_checked_field("Articles and preprints")

    click_link "Reports"
    within(".report-menu") { click_link "Publications" }
    expect(page).to have_link("To review (5)")
    expect(page).to have_css(".lead-card", count: 5)
    expect(page).to have_no_text("Types to review")
  end
end
