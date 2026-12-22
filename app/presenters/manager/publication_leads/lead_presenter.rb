# frozen_string_literal: true

# One FAIR Station lead as a card on Part 5 (spec §9.2, §9.3).
class Manager::PublicationLeads::LeadPresenter
  SHORT_LIST_COUNT = 3
  KINDS = %w[
    article preprint conference_paper book book_chapter dissertation dataset report software
  ].freeze

  LinkedProject = Data.define(:id, :title, :in_rams)

  delegate :match_id, :status, :title, :doi, :venue, :published_year, :decision,
    :high_confidence?, :openalex_only?, to: :lead

  # Looks up the RAMS projects for all the leads at once, not once per card.
  # Only projects with a visit at this reserve count, so every project link
  # opens under this reserve.
  def self.wrap(leads, reserve:)
    ids = leads.flat_map { |lead| [ *lead.suggested_project_ids, lead.decision&.rams_project_id ] }.compact.uniq
    titles = ids.any? ? projects_at(reserve).where(id: ids).pluck(:id, :title).to_h : {}
    leads.map { |lead| new(lead, rams_project_titles: titles) }
  end

  def self.projects_at(reserve)
    Project.where(id: Visit.where(reserve: reserve).select(:project_id))
  end
  private_class_method :projects_at

  def initialize(lead, rams_project_titles:)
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

  def authors
    @authors ||= lead.authors.map do |author|
      Manager::PublicationLeads::Person.new(name: author.name, orcid: author.orcid)
    end
  end

  def first_authors
    authors.first(SHORT_LIST_COUNT)
  end

  def more_authors_count
    authors.size - first_authors.size
  end

  def headline_evidence
    present_evidence(lead.headline_evidence) if lead.headline_evidence
  end

  def evidence
    lead.evidence_by_points.map { |item| present_evidence(item) }
  end

  # FAIR Station gets its projects from RAMS, so they should all be here. One
  # that has since gone from RAMS, or has no visit at this reserve, is left out.
  def projects
    @projects ||= lead.suggested_projects
      .select { |project| rams_project_titles.key?(project.rams_project_id) }
      .map { |project| LinkedProject.new(id: project.rams_project_id, title: project.title, in_rams: true) }
  end

  def first_projects
    projects.first(SHORT_LIST_COUNT)
  end

  def more_projects_count
    projects.size - first_projects.size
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
    ).squish
  end

  # The project a confirmed lead was linked to, or nil when it was confirmed
  # for the reserve as a whole. A project deleted since, or with no visit at
  # this reserve any more, is named by its number and not linked.
  def confirmed_project
    id = decision&.rams_project_id
    return if id.nil?

    title = rams_project_titles.fetch(id) do
      I18n.t("manager.publication_leads.card.project_not_at_reserve", id: id)
    end
    LinkedProject.new(id: id, title: title, in_rams: rams_project_titles.key?(id))
  end

  def dismiss_reason
    reason = decision&.dismiss_reason
    I18n.t("manager.publication_leads.dismiss_reasons.#{reason}") if reason.present?
  end

  def dismiss_note
    decision.note.presence if decision&.status == "dismissed"
  end

  private

  attr_reader :lead, :rams_project_titles

  def present_evidence(item)
    Manager::PublicationLeads::EvidencePresenter.new(item, projects: projects)
  end
end
