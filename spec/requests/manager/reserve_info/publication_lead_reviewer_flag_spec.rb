# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Staff and Notifications publication lead reviewer flag", type: :request do
  def administrator_at(reserve)
    user = create(:user, :confirmed)
    create(:reserve_personnel, reserve: reserve, user: user, role: "Administrator")
    user
  end

  it "shows the reviewer checkbox when the reserve has publication leads turned on" do
    reserve = create(:reserve, leads_enabled: true)
    sign_in(administrator_at(reserve))

    get new_manager_reserve_reserve_info_staff_and_notification_path(reserve)

    expect(response).to be_ok
    expect(response.body).to include(I18n.t("manager.reserve_info.staff_and_notifications.reserve_personnel_field.review_publication_leads"))
  end

  it "hides the reviewer checkbox when publication leads are off" do
    reserve = create(:reserve, leads_enabled: false)
    sign_in(administrator_at(reserve))

    get new_manager_reserve_reserve_info_staff_and_notification_path(reserve)

    expect(response).to be_ok
    expect(response.body).not_to include(I18n.t("manager.reserve_info.staff_and_notifications.reserve_personnel_field.review_publication_leads"))
  end

  it "saves the reviewer flag when an Administrator edits staff" do
    reserve = create(:reserve, leads_enabled: true)
    sign_in(administrator_at(reserve))
    colleague = create(:reserve_personnel, reserve: reserve, review_publication_leads: true)

    patch manager_reserve_reserve_info_staff_and_notification_path(reserve, colleague),
      params: { reserve_personnel: { review_publication_leads: "0" } }

    expect(colleague.reload.review_publication_leads).to be(false)
  end
end
