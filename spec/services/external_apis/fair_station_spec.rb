# frozen_string_literal: true

require "rails_helper"

RSpec.describe ExternalApis::FairStation do
  def client_in(environment, env = {})
    allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new(environment))
    names = %w[FAIR_STATION_API_URL FAIR_STATION_FAKE]
    saved = names.index_with { |name| ENV.fetch(name, nil) }
    names.each { |name| ENV[name] = env[name] }
    described_class.client
  ensure
    saved.each { |name, value| ENV[name] = value }
  end

  it "uses the fake client in development and test" do
    expect(client_in("development")).to be_a(ExternalApis::FairStation::FakeClient)
    expect(client_in("test")).to be_a(ExternalApis::FairStation::FakeClient)
  end

  it "never serves fixture data outside development and test" do
    %w[dev_server staging production].each do |environment|
      expect(client_in(environment)).to be_a(ExternalApis::FairStation::UnavailableClient)
      expect(client_in(environment, "FAIR_STATION_API_URL" => "https://fair.example.test"))
        .to be_a(ExternalApis::FairStation::UnavailableClient)
    end
  end

  it "can be forced unavailable in development, to show the error state" do
    expect(client_in("development", "FAIR_STATION_FAKE" => "unavailable"))
      .to be_a(ExternalApis::FairStation::UnavailableClient)
  end

  it "doesn't use the fake client once a real API URL is set" do
    expect(client_in("development", "FAIR_STATION_API_URL" => "https://fair.example.test"))
      .not_to be_a(ExternalApis::FairStation::FakeClient)
  end
end
