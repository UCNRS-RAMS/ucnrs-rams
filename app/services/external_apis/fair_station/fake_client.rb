# frozen_string_literal: true

module ExternalApis
  module FairStation
    # Stands in for FAIR Station in development and test. It serves the
    # fixture's leads for any reserve and applies decisions with the same
    # transition rules as §5.3. Decisions live in tmp/ in development, so they
    # survive restarts (delete the file to reset), and in memory in test.
    #
    # It sits in app/ rather than spec/ because the development server uses it
    # too. Production loads the class at boot but never builds one
    # (FairStation.client), so the fixture under spec/ is never read there.
    # It copies FAIR Station's transition rules, so if §5.3 changes, this
    # needs the same change.
    class FakeClient < Client
      FIXTURE_PATH = Rails.root.join("spec/fixtures/files/fair_station/leads_response.json")
      DEVELOPMENT_STORE_PATH = Rails.root.join("tmp/fair_station_fake_decisions.json")

      TRANSITIONS = {
        "confirmed" => %w[pending deferred],
        "dismissed" => %w[pending deferred dismissed],
        "deferred" => %w[pending deferred],
        "pending" => %w[deferred dismissed]
      }.freeze

      class MemoryStore
        def self.shared
          @shared ||= new
        end

        def initialize
          @data = {}
          @lock = Mutex.new
        end

        def read
          @lock.synchronize { @data.deep_dup }
        end

        def update
          @lock.synchronize { yield @data }
        end

        def clear
          @lock.synchronize { @data = {} }
        end
      end

      class FileStore
        def initialize(path)
          @path = Pathname.new(path)
        end

        def read
          @path.exist? ? JSON.parse(@path.read) : {}
        end

        def update
          data = read
          result = yield data
          @path.dirname.mkpath
          @path.write(JSON.pretty_generate(data))
          result
        end
      end

      def self.default_store
        Rails.env.development? ? FileStore.new(DEVELOPMENT_STORE_PATH) : MemoryStore.shared
      end

      def initialize(store: self.class.default_store, fixture_path: FIXTURE_PATH)
        super()
        @store = store
        @fixture_path = fixture_path
      end

      def leads(reserve_id:, status:, page: 1, exclude_kinds: [])
        raise Invalid, "Unknown status #{status.inspect}" unless STATUSES.include?(status)

        all = all_leads(reserve_id)
        selected = select_leads(all, status, exclude_kinds)
        counts = counts_for(all, exclude_kinds)
        return LeadPage.new(leads: selected, status: status, counts: counts) if status == "pending"

        page = [ page.to_i, 1 ].max
        total_pages = [ (selected.size / PER_PAGE.to_f).ceil, 1 ].max
        LeadPage.new(
          leads: selected.slice((page - 1) * PER_PAGE, PER_PAGE) || [],
          status: status,
          counts: counts,
          page: page,
          total_pages: total_pages,
        )
      end

      def lead(match_id:, reserve_id:)
        all_leads(reserve_id).find { |lead| lead.match_id == match_id.to_i } ||
          raise(NotFound, "No lead #{match_id} for reserve #{reserve_id}")
      end

      def decide(match_id:, reserve_id:, status:, user:, project_id: nil, dismiss_reason: nil, note: nil,
        exclude_kinds: [])
        raise Invalid, "Unknown status #{status.inspect}" unless TRANSITIONS.key?(status)
        if dismiss_reason.present? && DISMISS_REASONS.exclude?(dismiss_reason)
          raise Invalid, "Unknown dismiss reason #{dismiss_reason.inspect}"
        end

        current = lead(match_id: match_id, reserve_id: reserve_id)
        raise AlreadyDecided, current unless TRANSITIONS.fetch(status).include?(current.status)

        state = state_after(current, status, user: user, project_id: project_id,
          dismiss_reason: dismiss_reason, note: note)
        @store.update { |data| data[store_key(reserve_id, match_id)] = state }

        DecisionResult.new(
          lead: lead(match_id: match_id, reserve_id: reserve_id),
          counts: counts_for(all_leads(reserve_id), exclude_kinds),
        )
      end

      private

      def fixture_leads
        @fixture_leads ||= JSON.parse(File.read(@fixture_path)).fetch("data")
      end

      def all_leads(reserve_id)
        states = @store.read
        fixture_leads.map do |json|
          state = states[store_key(reserve_id, json.fetch("match_id"))]
          Lead.from_json(state ? json.merge(state) : json)
        end
      end

      def select_leads(all, status, exclude_kinds)
        with_status = all.select { |lead| lead.status == status }
        case status
        when "pending"
          kept(with_status, exclude_kinds).sort_by { |lead| -lead.score.to_f }.first(PER_PAGE)
        when "deferred"
          kept(with_status, exclude_kinds).sort_by { |lead| -lead.deferral.deferred_at.to_f }
        else
          with_status.sort_by { |lead| -lead.decision.decided_at.to_f }
        end
      end

      def kept(leads, exclude_kinds)
        excluded = Array(exclude_kinds).map(&:to_s)
        leads.reject { |lead| excluded.include?(lead.kind) }
      end

      def counts_for(all, exclude_kinds)
        STATUSES.index_with { |status| select_leads(all, status, exclude_kinds).size }
      end

      def store_key(reserve_id, match_id)
        "#{reserve_id}:#{match_id}"
      end

      def state_after(current, status, user:, project_id:, dismiss_reason:, note:)
        now = Time.current.utc.iso8601
        person = { "rams_user_id" => user.id, "name" => user.full_name }

        case status
        when "pending"
          { "status" => "pending", "deferral" => nil, "decision" => nil }
        when "deferred"
          {
            "status" => "deferred",
            "decision" => nil,
            "deferral" => { "note" => note.presence, "deferred_by" => person, "deferred_at" => now }
          }
        when "confirmed"
          {
            "status" => "confirmed",
            "deferral" => nil,
            "decision" => decision_json("confirmed", person, now,
              rams_project_id: project_id, zotero_status: "queued")
          }
        when "dismissed"
          decided_by, decided_at =
            if current.status == "dismissed"
              [ current.decision.decided_by.to_h.stringify_keys, current.decision.decided_at.utc.iso8601 ]
            else
              [ person, now ]
            end
          {
            "status" => "dismissed",
            "deferral" => nil,
            "decision" => decision_json("dismissed", decided_by, decided_at,
              dismiss_reason: dismiss_reason, note: note)
          }
        end
      end

      def decision_json(status, decided_by, decided_at, rams_project_id: nil, dismiss_reason: nil, note: nil,
        zotero_status: nil)
        {
          "status" => status,
          "rams_project_id" => rams_project_id,
          "dismiss_reason" => dismiss_reason.presence,
          "note" => note.presence,
          "decided_by" => decided_by,
          "decided_at" => decided_at,
          "zotero_status" => zotero_status
        }
      end
    end
  end
end
