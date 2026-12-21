# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Reserve Info publications", type: :request do
  let(:reserve) { create(:reserve, leads_enabled: true) }

  def personnel_at(reserve, reviewer: false, role: "Administrator")
    user = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: user, role: role, review_publication_leads: reviewer)
    user
  end

  def save_types(*groups)
    patch manager_reserve_reserve_info_publications_path(reserve),
      params: { publication_lead_settings_form: { kind_groups: [ "", *groups ] } }
  end

  def hidden_groups
    reserve.reload.publication_lead_excluded_kinds
  end

  it "starts with every type ticked" do
    sign_in(personnel_at(reserve))

    get edit_manager_reserve_reserve_info_publications_path(reserve)

    expect(response).to be_ok
    page = Nokogiri::HTML(response.body)
    boxes = page.css("input[type=checkbox]")
    expect(boxes.map { |box| box["value"] }).to eq(%w[articles books theses datasets reports software other])
    expect(boxes).to all(satisfy { |box| box["checked"] })
    expect(page.at_css(".reserve-info-menu a.active").text).to eq("Publications")
    expect(page.at_css("fieldset")["disabled"]).to be_nil
    expect(page.at_css(".reserve-info button").text).to eq("Save Changes")
  end

  it "hides the unticked types from the leads and logs the change" do
    user = personnel_at(reserve)
    sign_in(user)

    expect { save_types("articles", "books", "theses") }.to change(Log, :count).by(1)

    expect(response).to redirect_to(edit_manager_reserve_reserve_info_publications_path(reserve))
    expect(hidden_groups).to eq(%w[datasets reports software other])
    log = Log.last
    expect(log).to have_attributes(action: "publication_lead_settings_updated", record: reserve, reserve: reserve, user: user)
    expect(JSON.parse(log.metadata)).to eq("hidden_before" => [], "hidden_after" => %w[datasets reports software other])
    follow_redirect!
    expect(response.body).to include("Saved the types to review.")

    get manager_reserve_publication_leads_path(reserve)
    expect(response.body).to include("To review (5)", "publication_lead_9001")
    expect(response.body).not_to include("publication_lead_9004")
  end

  it "keeps the choice for everyone at that reserve, and only that reserve" do
    other_reserve = create(:reserve, leads_enabled: true)
    sign_in(personnel_at(reserve))
    save_types("datasets")

    sign_in(personnel_at(reserve, role: "View Only"))
    get manager_reserve_publication_leads_path(reserve)
    expect(response.body).to include("To review (1)", "publication_lead_9004")

    sign_in(personnel_at(other_reserve))
    get manager_reserve_publication_leads_path(other_reserve)
    expect(response.body).to include("To review (8)")
  end

  it "shows the types to other personnel, who can't change them" do
    sign_in(personnel_at(reserve, role: "View Only", reviewer: true))

    get edit_manager_reserve_reserve_info_publications_path(reserve)

    page = Nokogiri::HTML(response.body)
    expect(page.at_css("fieldset")["disabled"]).to be_present
    expect(page.at_css(".reserve-info button")).to be_nil
    expect(page.at_css(".reserve-info").text).to include("An Administrator at the reserve can change these.")

    save_types("articles")
    expect(hidden_groups).to eq([])
  end

  it "lets a super admin change them" do
    sign_in(create(:user, :confirmed, admin: true))

    save_types("articles")

    expect(hidden_groups).to eq(%w[books theses datasets reports software other])
  end

  it "still shows a decided lead after its type is hidden" do
    administrator = personnel_at(reserve, reviewer: true)
    ExternalApis::FairStation::FakeClient.new
      .decide(match_id: 9004, reserve_id: reserve.id, status: "confirmed", user: administrator)
    sign_in(administrator)

    save_types("articles")

    get manager_reserve_publication_leads_path(reserve, status: "confirmed")
    expect(response.body).to include("Confirmed (1)", "publication_lead_9004")
  end

  it "keeps the hidden types out of the count after a decision" do
    reserve.update!(publication_lead_excluded_kinds: %w[datasets reports software other])
    sign_in(personnel_at(reserve, reviewer: true))

    post manager_reserve_publication_lead_dismissal_path(reserve, 9002), params: { tab: "pending" },
      headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }

    expect(response.body).to include("To review (4)", "Dismissed (1)")
  end

  it "won't hide every type" do
    sign_in(personnel_at(reserve))

    expect { save_types }.not_to change(Log, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Choose at least one type.")
    expect(hidden_groups).to eq([])
  end

  it "ignores a type it doesn't know" do
    sign_in(personnel_at(reserve))

    save_types("posters", "books")

    expect(hidden_groups).to eq(%w[articles theses datasets reports software other])
  end

  it "saves for a reserve whose other details are incomplete" do
    sign_in(personnel_at(reserve))
    reserve.address_country = nil
    reserve.save!(validate: false)

    save_types("articles")

    expect(hidden_groups).not_to include("articles")
    expect(hidden_groups).to include("books")
  end

  it "turns away people who aren't personnel at the reserve" do
    sign_in(personnel_at(create(:reserve, leads_enabled: true)))

    get edit_manager_reserve_reserve_info_publications_path(reserve)
    expect(response).not_to be_ok

    save_types("articles")
    expect(hidden_groups).to eq([])
  end

  it "is not found, and not in the menu, when the reserve doesn't have leads turned on" do
    reserve.update!(leads_enabled: false)
    sign_in(personnel_at(reserve))

    get edit_manager_reserve_reserve_info_publications_path(reserve)
    expect(response).to have_http_status(:not_found)

    get edit_manager_reserve_reserve_info_directions_path(reserve)
    expect(Nokogiri::HTML(response.body).css(".reserve-info-menu a").map(&:text)).not_to include("Publications")
  end
end
