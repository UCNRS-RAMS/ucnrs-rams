require "rails_helper"

RSpec.describe "Cookie banner", type: :system, js: true do
  before do
    allow(Rails.application.config.x).to receive(:matomo_enabled).and_return(true)
    # Accepting analytics loads matomo.js from Matomo's server; keep tests off it.
    page.driver.browser.execute_cdp("Network.enable")
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: [ "*matomo.cdlib.org*" ])

    sign_in(create(:user, :confirmed))
  end

  it "shows an accessible banner" do
    visit projects_path

    expect(page).to have_css("#klaro-cookie-notice", visible: true)
    expect(page).to be_axe_clean.within("#klaro-cookie-notice")
  end

  it "hides the banner and leaves analytics off when only necessary cookies are allowed" do
    visit projects_path
    click_button "Allow only necessary cookies"

    expect(page).to have_no_css("#klaro-cookie-notice", visible: true)
    expect(page.evaluate_script("window.ramsMatomoConsent === true")).to be false
    expect(page.evaluate_script("window.ramsMatomoLoaded === true")).to be false
  end

  it "hides the banner and turns analytics on when all cookies are allowed" do
    visit projects_path
    click_button "Allow all cookies"

    expect(page).to have_no_css("#klaro-cookie-notice", visible: true)
    expect(page.evaluate_script("window.ramsMatomoConsent")).to be true
    expect(page.evaluate_script("window.ramsMatomoLoaded")).to be true
  end

  it "reopens the cookie settings from the footer link" do
    visit projects_path
    click_button "Allow only necessary cookies"
    expect(page).to have_no_css("#klaro-cookie-notice", visible: true)

    click_link "Cookie Settings"

    expect(page).to have_css(".cookie-modal", text: "Cookie Settings", visible: true)
  end
end
