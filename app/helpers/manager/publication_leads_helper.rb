# frozen_string_literal: true

# People and projects named on a FAIR Station lead card (spec §9.2, §9.3).
module Manager::PublicationLeadsHelper
  def publication_lead_title(lead)
    return lead.title if lead.title_url.nil?

    publication_lead_new_tab_link(lead.title, lead.title_url,
      hint: t("manager.publication_leads.card.opens_in_new_tab"))
  end

  # The line under the title: the DOI, or the OpenAlex record without one.
  def publication_lead_identifier(lead)
    return t("manager.publication_leads.card.doi", doi: lead.doi) if lead.doi.present?
    return if lead.openalex_url.nil?

    publication_lead_new_tab_link(t("manager.publication_leads.card.view_openalex"), lead.openalex_url,
      hint: t("manager.publication_leads.card.opens_in_new_tab"))
  end

  # Why FAIR Station suggested the lead. Names only: the author line and the
  # evidence already link to ORCID.
  def publication_lead_reason(evidence)
    names = evidence.people.map(&:name)

    t(
      "manager.publication_leads.signals.#{evidence.reason_key}_html",
      station_name: evidence.station_name,
      name: names.first,
      names: to_sentence(names),
    )
  end

  def publication_lead_people(people)
    safe_join(people.map { |person| publication_lead_person(person) }, ", ")
  end

  # "Wren Halloway (ORCID)". The link says ORCID, not the name, so people get
  # to know it.
  def publication_lead_person(person)
    return person.name if person.orcid_url.nil?

    orcid_link = publication_lead_new_tab_link(t("manager.publication_leads.card.orcid"), person.orcid_url,
      hint: t("manager.publication_leads.card.orcid_record", name: person.name))
    safe_join([ person.name, " (", orcid_link, ")" ])
  end

  def publication_lead_project(project)
    return project.title unless project.in_rams

    publication_lead_new_tab_link(project.title, manager_reserve_project_path(current_reserve, project.id),
      hint: t("manager.publication_leads.card.opens_in_new_tab"))
  end

  def publication_lead_projects(projects)
    safe_join(projects.map { |project| publication_lead_project(project) }, "; ")
  end

  private

  def publication_lead_new_tab_link(text, url, hint:)
    link_to(url, target: "_blank", rel: "noopener") do
      safe_join([ text, tag.span(" #{hint}", class: "visually-hidden") ])
    end
  end
end
