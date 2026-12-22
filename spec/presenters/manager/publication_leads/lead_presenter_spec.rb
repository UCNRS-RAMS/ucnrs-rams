# frozen_string_literal: true

require "rails_helper"

RSpec.describe Manager::PublicationLeads::LeadPresenter do
  let(:reserve) { create(:reserve) }

  def lead_with(overrides = {})
    ExternalApis::FairStation::Lead.from_json(
      {
        match_id: 1,
        status: "pending",
        confidence: "review",
        output: { kind: "article", title: "A title", authors: [] },
        projects: [],
        evidence: []
      }.deep_merge(overrides),
    )
  end

  def present(lead)
    described_class.wrap([ lead ], reserve: reserve).first
  end

  def project_at(reserve, title:)
    project = create(:project, title: title)
    create(:visit, project: project, reserve: reserve)
    project
  end

  def decision(overrides = {})
    {
      decision: {
        status: "confirmed",
        decided_by: { rams_user_id: 1, name: "Wren Halloway" },
        decided_at: "2026-12-21T17:00:00Z"
      }.merge(overrides)
    }
  end

  describe ".wrap" do
    it "keeps suggested projects with a visit at the reserve, in FAIR Station's order" do
      second = project_at(reserve, title: "Second")
      first = project_at(reserve, title: "First")
      lead = lead_with(projects: [ { rams_project_id: first.id, title: "First" }, { rams_project_id: second.id, title: "Second" } ])

      expect(present(lead).projects.map(&:id)).to eq([ first.id, second.id ])
    end

    it "leaves out suggested projects that are at another reserve or gone from RAMS" do
      here = project_at(reserve, title: "Here")
      elsewhere = project_at(create(:reserve), title: "Elsewhere")
      lead = lead_with(projects: [ here, elsewhere ].map { |project| { rams_project_id: project.id, title: project.title } } +
        [ { rams_project_id: 0, title: "Gone" } ])

      expect(present(lead).projects.map(&:title)).to eq([ "Here" ])
    end

    it "looks up the projects for every lead in one query" do
      leads = Array.new(3) do |index|
        project = project_at(reserve, title: "Project #{index}")
        lead_with(match_id: index, projects: [ { rams_project_id: project.id, title: project.title } ])
      end

      queries = 0
      counter = ->(*, payload) { queries += 1 if payload[:sql].include?("`projects`") }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
        described_class.wrap(leads, reserve: reserve).each(&:projects)
      end

      expect(queries).to eq(1)
    end
  end

  describe "the card" do
    it "labels a strong match and a possible one" do
      expect(present(lead_with(confidence: "high"))).to have_attributes(
        badge_label: "Strong match", badge_class: "lead-badge lead-badge--strong",
      )
      expect(present(lead_with)).to have_attributes(
        badge_label: "Possible match", badge_class: "lead-badge lead-badge--possible",
      )
    end

    it "joins the venue, year and kind, and calls an unknown kind Other" do
      lead = lead_with(output: { kind: "podcast", venue: "Field Notes", published_year: 2025 })

      expect(present(lead).details_line).to eq("Field Notes · 2025 · Other")
    end

    it "links the title to the DOI, or to OpenAlex when there is no DOI" do
      with_doi = present(lead_with(output: { doi: "10.5555/abc", url: "https://openalex.org/W1" }))
      openalex = present(lead_with(output: { url: "https://openalex.org/W1" }))
      elsewhere = present(lead_with(output: { url: "https://example.test/paper" }))

      expect([ with_doi.title_url, with_doi.openalex_url ]).to eq([ "https://doi.org/10.5555/abc", nil ])
      expect([ openalex.title_url, openalex.openalex_url ]).to eq([ nil, "https://openalex.org/W1" ])
      expect([ elsewhere.title_url, elsewhere.openalex_url ]).to eq([ nil, nil ])
    end

    it "shows the first three authors and counts the rest" do
      authors = Array.new(5) { |index| { name: "Author #{index}" } }
      lead = present(lead_with(output: { authors: authors }))

      expect(lead.first_authors.map(&:name)).to eq([ "Author 0", "Author 1", "Author 2" ])
      expect(lead.more_authors_count).to eq(2)
    end

    it "puts the evidence with the most points first" do
      lead = present(lead_with(evidence: [ { signal: "topic", points: 10 }, { signal: "pi_orcid", points: 30 } ]))

      expect(lead.headline_evidence.reason_key).to eq("pi_orcid")
      expect(lead.evidence.map(&:reason_key)).to eq(%w[pi_orcid topic])
    end
  end

  describe "a decided lead" do
    it "says who confirmed it and when" do
      lead = present(lead_with(decision))

      expect(lead.decided_line).to eq("Confirmed by Wren Halloway on Dec 21, 2026")
    end

    it "says someone when FAIR Station doesn't send a name" do
      lead = present(lead_with(decision(decided_by: nil)))

      expect(lead.decided_line).to start_with("Confirmed by someone on")
    end

    it "links the project a lead was confirmed to" do
      project = project_at(reserve, title: "Tick survey")
      lead = present(lead_with(decision(rams_project_id: project.id)))

      expect(lead.confirmed_project).to have_attributes(id: project.id, title: "Tick survey", in_rams: true)
    end

    it "names the project by its number, unlinked, when it isn't at the reserve any more" do
      lead = present(lead_with(decision(rams_project_id: 12345)))

      expect(lead.confirmed_project).to have_attributes(
        id: 12345, title: "Project #12345 (no longer at this reserve)", in_rams: false,
      )
    end

    it "has no project when the lead was confirmed for the reserve as a whole" do
      expect(present(lead_with(decision)).confirmed_project).to be_nil
    end

    it "gives the dismiss reason and note only for a dismissed lead" do
      dismissed = present(lead_with(decision(status: "dismissed", dismiss_reason: "other", note: "A blog post")))
      confirmed = present(lead_with(decision(note: "Kept")))

      expect([ dismissed.dismiss_reason, dismissed.dismiss_note ]).to eq([ "Other", "A blog post" ])
      expect(confirmed.dismiss_note).to be_nil
    end
  end
end
