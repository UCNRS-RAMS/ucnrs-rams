# frozen_string_literal: true

module ExternalApis
  module FairStation
    # The calls RAMS makes to FAIR Station. Every implementation raises
    # Unavailable, NotFound, Invalid or AlreadyDecided rather than returning nil.
    class Client
      STATUSES = %w[pending deferred confirmed dismissed].freeze
      DISMISS_REASONS = %w[not_this_reserve duplicate not_research_output other].freeze
      PER_PAGE = 30

      # GET /api/v1/reserves/:reserve_id/leads (§5.1) → LeadPage
      def leads(reserve_id:, status:, page: 1, exclude_kinds: [])
        raise NotImplementedError
      end

      # GET /api/v1/leads/:match_id (§5.2) → Lead
      def lead(match_id:, reserve_id:)
        raise NotImplementedError
      end

      # POST /api/v1/leads/:match_id/decision (§5.3) → DecisionResult
      def decide(match_id:, reserve_id:, status:, user:, project_id: nil, dismiss_reason: nil, note: nil,
        exclude_kinds: [])
        raise NotImplementedError
      end
    end
  end
end
