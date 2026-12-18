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
      expect(page).to have_text("Source: dmp_works")
    end
    expect(page).to be_axe_clean.within(".report")

    within("#publication_lead_9001") { click_link "Confirm" }
    within("#modal") do
      expect(page).to have_checked_field("#90001 Tick-borne allergy dynamics")
      expect(page).to be_axe_clean.within("#modal")
      fill_in "Note (optional)", with: "Wren's paper"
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
    expect(page).to have_text("Wren's paper")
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
end
