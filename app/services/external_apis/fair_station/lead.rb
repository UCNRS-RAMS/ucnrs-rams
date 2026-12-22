# frozen_string_literal: true

module ExternalApis
  module FairStation
    # One lead as FAIR Station returns it (§5.1 `data` item). Not persisted.
    class Lead
      Author = Data.define(:name, :orcid)
      SuggestedProject = Data.define(:rams_project_id, :title)
      Person = Data.define(:rams_user_id, :name)
      Evidence = Data.define(:signal, :points, :rams_project_id, :source, :details)
      Deferral = Data.define(:note, :deferred_by, :deferred_at)
      Decision = Data.define(:status, :rams_project_id, :dismiss_reason, :note, :decided_by, :decided_at)

      attr_reader :match_id, :status, :score, :confidence, :first_found_at, :last_seen_at,
        :kind, :title, :venue, :published_year, :doi, :url, :authors,
        :suggested_projects, :evidence, :deferral, :decision

      def self.from_json(json)
        new(json.deep_stringify_keys)
      end

      def initialize(json)
        output = json.fetch("output")
        @match_id = json.fetch("match_id")
        @status = json.fetch("status")
        @score = json["score"]
        @confidence = json["confidence"]
        @first_found_at = parse_time(json["first_found_at"])
        @last_seen_at = parse_time(json["last_seen_at"])
        @kind = output["kind"].presence || "other"
        @title = output.fetch("title")
        @venue = output["venue"]
        @published_year = output["published_year"]
        @doi = output["doi"]
        @url = output["url"]
        @authors = Array(output["authors"]).map { |author| Author.new(name: author["name"], orcid: author["orcid"]) }
        @suggested_projects = Array(json["projects"]).map do |project|
          SuggestedProject.new(rams_project_id: project["rams_project_id"], title: project["title"])
        end
        @evidence = Array(json["evidence"]).map { |item| build_evidence(item) }
        @deferral = build_deferral(json["deferral"])
        @decision = build_decision(json["decision"])
      end

      # The strongest reason, shown on the collapsed card: most points, and the
      # first in FAIR Station's order on a tie.
      def headline_evidence
        evidence.each_with_index.max_by { |item, index| [ item.points.to_i, -index ] }&.first
      end

      def evidence_by_points
        evidence.each_with_index.sort_by { |item, index| [ -item.points.to_i, index ] }.map(&:first)
      end

      def high_confidence?
        confidence == "high"
      end

      def openalex_only?
        doi.blank? && url.to_s.start_with?("https://openalex.org/")
      end

      def suggested_project_ids
        suggested_projects.map(&:rams_project_id)
      end

      private

      def parse_time(value)
        value.present? ? Time.zone.parse(value) : nil
      end

      def build_evidence(item)
        Evidence.new(
          signal: item["signal"].to_s,
          points: item["points"].to_i,
          rams_project_id: item["rams_project_id"],
          source: item["source"],
          details: (item["details"] || {}).with_indifferent_access,
        )
      end

      def build_person(json)
        return nil if json.blank?

        Person.new(rams_user_id: json["rams_user_id"], name: json["name"])
      end

      def build_deferral(json)
        return nil if json.blank?

        Deferral.new(
          note: json["note"],
          deferred_by: build_person(json["deferred_by"]),
          deferred_at: parse_time(json["deferred_at"]),
        )
      end

      def build_decision(json)
        return nil if json.blank?

        Decision.new(
          status: json["status"],
          rams_project_id: json["rams_project_id"],
          dismiss_reason: json["dismiss_reason"],
          note: json["note"],
          decided_by: build_person(json["decided_by"]),
          decided_at: parse_time(json["decided_at"]),
        )
      end
    end
  end
end
