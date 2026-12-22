# frozen_string_literal: true

module ExternalApis
  module FairStation
    class UnavailableClient < Client
      def leads(**)
        raise Unavailable, "FAIR Station isn't configured"
      end

      def lead(**)
        raise Unavailable, "FAIR Station isn't configured"
      end

      def decide(**)
        raise Unavailable, "FAIR Station isn't configured"
      end
    end
  end
end
