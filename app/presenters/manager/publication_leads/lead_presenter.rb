# frozen_string_literal: true

# One FAIR Station lead as a card on Part 5 (spec §9.2, §9.3).
class Manager::PublicationLeads::LeadPresenter
  SHORT_AUTHOR_COUNT = 3
  KINDS = %w[
    article preprint conference_paper book book_chapter dissertation dataset report software
  ].freeze

  delegate :match_id, :status, :title, :doi, :venue, :published_year, :decision, :deferral,
    :high_confidence?, :openalex_only?, :authors, :suggested_projects, to: :lead

  def initialize(lead, rams_project_titles: {})
    @lead = lead
    @rams_project_titles = rams_project_titles
  end

  def dom_id
    "publication_lead_#{match_id}"
  end

  def title_url
    "https://doi.org/#{doi}" if doi.present?
  end

  def openalex_url
    lead.url if openalex_only?
  end

  def badge_label
    I18n.t("manager.publication_leads.badge.#{high_confidence? ? 'strong' : 'possible'}")
  end

  def badge_class
    high_confidence? ? "lead-badge lead-badge--strong" : "lead-badge lead-badge--possible"
  end

  def kind_label
    key = KINDS.include?(lead.kind) ? lead.kind : "other"
    I18n.t("manager.publication_leads.kinds.#{key}")
  end

  def details_line
    [ venue, published_year, kind_label ].compact_blank.join(" · ")
  end

  def short_authors
    names = authors.first(SHORT_AUTHOR_COUNT).map(&:name).join(", ")
    return names if more_authors_count.zero?

    I18n.t("manager.publication_leads.card.more_authors", names: names, count: more_authors_count)
  end

  def more_authors?
    more_authors_count.positive?
  end

  def headline_reason
    evidence = lead.headline_evidence
    Manager::PublicationLeads::EvidencePresenter.new(evidence, lead).reason if evidence
  end

  def evidence
    lead.evidence_by_points.map { |item| Manager::PublicationLeads::EvidencePresenter.new(item, lead) }
  end

  def project_line
    first, *rest = suggested_projects
    return I18n.t("manager.publication_leads.card.reserve_level") if first.nil?
    return first.title if rest.empty?

    I18n.t("manager.publication_leads.card.more_projects", title: first.title, count: rest.size)
  end

  def first_found_on
    I18n.l(lead.first_found_at.to_date, format: :publication_lead) if lead.first_found_at
  end

  def decided_line
    return if decision.nil?

    I18n.t(
      "manager.publication_leads.card.#{decision.status}_by",
      name: decision.decided_by&.name || I18n.t("manager.publication_leads.card.someone"),
      date: decision.decided_at ? I18n.l(decision.decided_at.to_date, format: :publication_lead) : "",
      detail: decided_detail,
    ).squish.delete_suffix(" ·")
  end

  def decision_note
    decision&.note.presence
  end

  private

  attr_reader :lead, :rams_project_titles

  def more_authors_count
    [ authors.size - SHORT_AUTHOR_COUNT, 0 ].max
  end

  def decided_detail
    case decision.status
    when "confirmed"
      title = rams_project_titles[decision.rams_project_id] if decision.rams_project_id
      if decision.rams_project_id.nil?
        I18n.t("manager.publication_leads.card.reserve_level")
      else
        I18n.t("manager.publication_leads.card.project", title: title || "##{decision.rams_project_id}")
      end
    when "dismissed"
      if decision.dismiss_reason.present?
        I18n.t("manager.publication_leads.dismiss_reasons.#{decision.dismiss_reason}")
      end
    end
  end
end
