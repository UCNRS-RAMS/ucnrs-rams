# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Seeing FAIR Station publication leads on Part 5", js: true do
  it "loads the leads, shows their evidence and switches tabs" do
    reserve = create(:reserve, leads_enabled: true)
    viewer = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: viewer, role: "View Only")
    sign_in(viewer)

    visit report_part_5_manager_reserve_report_path(reserve, 2027)

    expect(page).to have_link("To review (8)")
    expect(page).to have_css(".lead-card", count: 8)
    within("#publication_lead_9001") do
      expect(page).to have_css(".lead-badge--strong", text: /strong match/i)
      find("summary", text: "Show evidence").click
      expect(page).to have_text("Source: FAIR Station Matching")
    end
    expect(page).to be_axe_clean.within(".report")

    click_link "Confirmed (0)"
    expect(page).to have_text("Nothing confirmed yet.")
  end
end
