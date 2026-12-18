# frozen_string_literal: true

# One reason FAIR Station gives for a lead (spec §5.4, §9.3). An unknown
# signal gets a generic reason rather than an error.
class Manager::PublicationLeads::EvidencePresenter
  SIGNALS = %w[station_name pi_orcid team_authors pi_name activity_title topic pi_institution].freeze
  ORCID_URL = "https://orcid.org/"
  ROR_URL = "https://ror.org/"

  Person = Data.define(:name, :orcid_url)
  Highlight = Data.define(:label, :fragment)
  Award = Data.define(:id, :funder)

  delegate :signal, :source, to: :evidence

  def initialize(evidence, lead)
    @evidence = evidence
    @lead = lead
  end

  def reason
    return I18n.t("manager.publication_leads.signals.unknown") unless SIGNALS.include?(signal)

    I18n.t(
      "manager.publication_leads.signals.#{signal}",
      station_name: details[:station_name],
      name: details.dig(:person, :name),
      names: people.map(&:name).to_sentence,
    )
  end

  def project_title
    return if evidence.rams_project_id.nil?

    lead.suggested_projects.find { |project| project.rams_project_id == evidence.rams_project_id }&.title
  end

  def people
    list = details[:people].presence || [ details[:person] ].compact
    list.map do |person|
      Person.new(name: person[:name], orcid_url: person[:orcid].present? ? "#{ORCID_URL}#{person[:orcid]}" : nil)
    end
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

  attr_reader :evidence, :lead

  def details
    evidence.details
  end
end
