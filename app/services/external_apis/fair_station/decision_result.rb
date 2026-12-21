# frozen_string_literal: true

module ExternalApis
  module FairStation
    # What a decision POST returns: the updated lead and fresh tab counts (§5.3).
    DecisionResult = Data.define(:lead, :counts)
  end
end
