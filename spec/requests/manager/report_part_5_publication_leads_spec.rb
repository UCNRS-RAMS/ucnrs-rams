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
  end

  it "keeps the UCOP sign-off and its fiscal year in their own area at the bottom" do
    reserve = create(:reserve, leads_enabled: true)
    sign_in(administrator_at(reserve))

    get report_part_5_manager_reserve_report_path(reserve, 2027)

    page = Nokogiri::HTML(response.body)
    expect(page.css(".fiscal-year-select").size).to eq(1)
    sign_off = page.at_css(".ucop-sign-off")
    expect(page.at_css(".report > :last-child")).to eq(sign_off)
    expect(sign_off.css(".fiscal-year-select a").map { |link| link["href"] })
      .to include(report_part_5_manager_reserve_report_path(reserve, 2026, anchor: "ucop_sign_off"))
    expect(sign_off.text).to include("Not ready yet")
    expect(sign_off.at_css("form button").text).to eq("Mark Part 5 ready for UCOP")
    expect(page.css(".report button").map(&:text)).not_to include(I18n.t("submit"))
  end

  it "marks Part 5 ready for that year, and back" do
    reserve = create(:reserve, leads_enabled: true)
    sign_in(administrator_at(reserve))
    part_5 = report_part_5_manager_reserve_report_path(reserve, 2027)

    patch manager_reserve_report_path(reserve, 2027), params: { annual_report: { part_5_approved: "1" } },
      headers: { "Referer" => part_5 }

    expect(response).to redirect_to(part_5)
    follow_redirect!
    sign_off = Nokogiri::HTML(response.body).at_css(".ucop-sign-off")
    expect(sign_off.at_css(".ucop-sign-off-badge").text.strip).to eq("Ready for UCOP")
    expect(sign_off.at_css("form button").text).to eq("Mark as not ready")
    expect(sign_off.at_css("input[name='annual_report[part_5_approved]']")["value"]).to eq("0")

    get report_part_5_manager_reserve_report_path(reserve, 2026)
    expect(Nokogiri::HTML(response.body).at_css(".ucop-sign-off-badge").text.strip).to eq("Not ready yet")
  end

  it "shows the sign-off without its button to people who can't sign off" do
    reserve = create(:reserve, leads_enabled: true)
    viewer = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: viewer, role: "View Only")

    [ viewer, create(:user, :confirmed, admin: true) ].each do |user|
      sign_in(user)
      get report_part_5_manager_reserve_report_path(reserve, 2027)

      sign_off = Nokogiri::HTML(response.body).at_css(".ucop-sign-off")
      expect(sign_off.text).to include("Not ready yet", "An Administrator at the reserve marks Part 5 ready for UCOP.")
      expect(sign_off.at_css("form")).to be_nil
    end
  end

  it "keeps the fiscal year at the top when leads are off" do
    reserve = create(:reserve, leads_enabled: false)
    sign_in(administrator_at(reserve))

    get report_part_5_manager_reserve_report_path(reserve, 2027)

    body = response.body
    expect(body.scan('class="fiscal-year-select"').size).to eq(1)
    expect(body.index('class="fiscal-year-select"')).to be < body.index('class="direction"')
    expect(body).to include("\"#{report_part_5_manager_reserve_report_path(reserve, 2026)}\"")
  end

  it "keeps the Zotero directions when leads are off" do
    reserve = create(:reserve, leads_enabled: false)
    sign_in(administrator_at(reserve))

    get report_part_5_manager_reserve_report_path(reserve, 2027)

    expect(response).to be_ok
    expect(response.body).to include(CGI.escapeHTML(I18n.t("manager.reports.report_part_5.direction_2")))
    expect(response.body).not_to include("publication_leads", "ucop-sign-off")
    expect(Nokogiri::HTML(response.body).at_css("form #review")).to be_present
  end
end
