# frozen_string_literal: true

module ExternalApis
  # Publication leads from FAIR Station: the API contract is
  # docs/specs/fair-station-publication-leads.md §5.
  module FairStation
    Error = Class.new(StandardError)
    Unavailable = Class.new(Error)
    NotFound = Class.new(Error)
    Invalid = Class.new(Error)

    class AlreadyDecided < Error
      attr_reader :lead

      def initialize(lead)
        @lead = lead
        super("Lead #{lead.match_id} is already #{lead.status}")
      end
    end

    # Fixture data only ever appears in development and test. Until
    # FairStation::HttpClient exists (spec D20), any other case gets the error
    # state rather than a broken page.
    def self.client
      return UnavailableClient.new unless Rails.env.development? || Rails.env.test?
      return UnavailableClient.new if ENV["FAIR_STATION_FAKE"] == "unavailable"
      return UnavailableClient.new if ENV["FAIR_STATION_API_URL"].present?

      FakeClient.new
    end
  end
end
