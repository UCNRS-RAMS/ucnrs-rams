# frozen_string_literal: true

module ExternalApis
  module FairStation
    # A page of leads for one tab, with the counts for every tab label (§5.1).
    class LeadPage
      attr_reader :leads, :status, :counts, :page, :total_pages

      def self.from_json(json)
        json = json.deep_stringify_keys
        meta = json.fetch("meta")
        new(
          leads: json.fetch("data").map { |lead| Lead.from_json(lead) },
          status: meta.fetch("status"),
          counts: meta.fetch("counts"),
          page: meta.fetch("page", 1),
          total_pages: meta.fetch("total_pages", 1),
        )
      end

      def initialize(leads:, status:, counts:, page: 1, total_pages: 1)
        @leads = leads
        @status = status
        @counts = Client::STATUSES.index_with { |name| counts.fetch(name, 0).to_i }
        @page = page
        @total_pages = total_pages
      end

      def previous_page
        page - 1 if page > 1
      end

      def next_page
        page + 1 if page < total_pages
      end
    end
  end
end
