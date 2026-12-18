# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Annual Report Part 5 with publication leads", type: :request do
  def administrator_at(reserve)
    user = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: user, role: "Administrator", review_publication_leads: true)
    user
  end

  it "loads the leads lazily and tucks the Zotero access details away" do
    reserve = create(:reserve, leads_enabled: true, zotero_url: "https://zotero.example.test/quail")
    sign_in(administrator_at(reserve))

    get report_part_5_manager_reserve_report_path(reserve, 2027)

    expect(response).to be_ok
    body = response.body
    frame = Nokogiri::HTML(body).at_css("turbo-frame#publication_leads")
    expect(frame).to be_present
    expect(frame["loading"]).to eq("lazy")
    expect(frame["src"]).to eq(manager_reserve_publication_leads_path(reserve))
    expect(body).to include("<details class=\"zotero-access\">", "https://zotero.example.test/quail")
    expect(body).not_to include(I18n.t("manager.reports.report_part_5.direction_2"))
    expect(body).to include(CGI.escapeHTML(I18n.t("manager.reports.report_part_5.review_help")))
  end

  it "keeps the Zotero directions when leads are off" do
    reserve = create(:reserve, leads_enabled: false)
    sign_in(administrator_at(reserve))

    get report_part_5_manager_reserve_report_path(reserve, 2027)

    expect(response).to be_ok
    expect(response.body).to include(CGI.escapeHTML(I18n.t("manager.reports.report_part_5.direction_2")))
    expect(response.body).not_to include("publication_leads")
  end

  it "still saves the approval box" do
    reserve = create(:reserve, leads_enabled: true)
    sign_in(administrator_at(reserve))

    patch manager_reserve_report_path(reserve, 2027), params: { annual_report: { part_5_approved: "1" } }

    expect(AnnualReport.find_by!(reserve: reserve, fiscal_year_ending: 2027).part_5_approved).to be(true)
  end
end
