# frozen_string_literal: true

# One reason FAIR Station gives for a lead (spec §5.4, §9.3). An unknown
# signal gets a generic reason rather than an error.
class Manager::PublicationLeads::EvidencePresenter
  SIGNALS = %w[station_name pi_orcid team_authors pi_name activity_title topic pi_institution].freeze
  ROR_URL = "https://ror.org/"

  Highlight = Data.define(:label, :fragment)
  Award = Data.define(:id, :funder)

  delegate :signal, :source, to: :evidence

  # projects: the lead's suggested projects, as LeadPresenter::LinkedProject.
  def initialize(evidence, projects: [])
    @evidence = evidence
    @projects = projects
  end

  # The reason's key in en.yml, under manager.publication_leads.signals.
  def reason_key
    SIGNALS.include?(signal) ? signal : "unknown"
  end

  def station_name
    details[:station_name]
  end

  def project
    projects.find { |project| project.id == evidence.rams_project_id }
  end

  def people
    list = details[:people].presence || [ details[:person] ].compact
    list.map { |person| Manager::PublicationLeads::Person.new(name: person[:name], orcid: person[:orcid]) }
  end

  # Raw FAIR Station fragments with <em> markup. Sanitize them in the view.
  def highlights
    { title: "in_title", abstract_text: "in_abstract" }.flat_map do |field, label|
      Array(details.dig(:highlights, field)).map do |fragment|
        Highlight.new(label: I18n.t("manager.publication_leads.evidence.#{label}"), fragment: fragment)
      end
    end
  end

  def institution_name
    details.dig(:institution, :name)
  end

  # Only link to ror.org, whatever FAIR Station sends.
  def institution_ror_url
    url = details.dig(:institution, :ror).to_s
    url if url.start_with?(ROR_URL)
  end

  def awards
    Array(details[:awards]).map { |award| Award.new(id: award[:id], funder: award[:funder]) }
  end

  private

  attr_reader :evidence, :projects

  def details
    evidence.details
  end
end
