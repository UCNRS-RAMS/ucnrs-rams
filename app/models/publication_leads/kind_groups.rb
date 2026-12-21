# frozen_string_literal: true

module PublicationLeads
  # The types of output a reserve can choose to review, and the FAIR Station
  # kinds in each (spec §9.6). Reserves store the groups they hide, so
  # anything new is shown until someone hides it.
  module KindGroups
    GROUPS = {
      "articles" => %w[article preprint conference_paper],
      "books" => %w[book book_chapter],
      "theses" => %w[dissertation],
      "datasets" => %w[dataset],
      "reports" => %w[report],
      "software" => %w[software],
      "other" => %w[
        audio_visual event image interactive_resource other output_management_plan peer_review physical_object
        sound standard
      ]
    }.freeze
    KEYS = GROUPS.keys.freeze

    def self.shown_at(reserve)
      KEYS - reserve.publication_lead_excluded_kinds
    end

    def self.excluded_kinds_at(reserve)
      GROUPS.slice(*reserve.publication_lead_excluded_kinds).values.flatten
    end
  end
end
