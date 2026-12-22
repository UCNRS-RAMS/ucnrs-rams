# frozen_string_literal: true

# An author or project team member named on a lead.
Manager::PublicationLeads::Person = Data.define(:name, :orcid) do
  def orcid_url
    "https://orcid.org/#{orcid}" if orcid.present?
  end
end
