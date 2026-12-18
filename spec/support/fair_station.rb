# frozen_string_literal: true

RSpec.configure do |config|
  config.before do
    ExternalApis::FairStation::FakeClient::MemoryStore.shared.clear
  end
end
