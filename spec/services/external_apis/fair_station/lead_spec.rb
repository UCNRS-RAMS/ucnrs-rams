# frozen_string_literal: true

require "rails_helper"

RSpec.describe ExternalApis::FairStation::Lead do
  def fixture_lead(match_id)
    json = JSON.parse(file_fixture("fair_station/leads_response.json").read)
    described_class.from_json(json.fetch("data").find { |lead| lead["match_id"] == match_id })
  end

  def lead_with(overrides = {})
    described_class.from_json(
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

  it "parses a lead from the fixture" do
    lead = fixture_lead(9001)

    expect(lead).to have_attributes(
      match_id: 9001,
      status: "pending",
      kind: "article",
      venue: "Journal of Cryptozoological Allergy",
      published_year: 2025,
      doi: "10.5555/fake.jca.2025.0001",
      suggested_project_ids: [ 90001 ],
    )
    expect(lead.authors.first).to have_attributes(name: "Wren Halloway", orcid: "0000-0000-0000-0001")
    expect(lead.first_found_at).to eq(Time.zone.parse("2026-11-10T06:12:00Z"))
    expect(lead).to be_high_confidence
    expect(lead.decision).to be_nil
  end

  it "picks the evidence with the most points as the headline" do
    lead = fixture_lead(9008)

    expect(lead.headline_evidence.signal).to eq("topic")
  end

  it "breaks a headline tie by FAIR Station's order" do
    lead = fixture_lead(9007)

    expect(lead.headline_evidence).to have_attributes(signal: "pi_orcid", rams_project_id: 90001)
  end

  it "orders all evidence by points, keeping FAIR Station's order on ties" do
    lead = fixture_lead(9007)

    expect(lead.evidence_by_points.map(&:signal)).to eq(%w[pi_orcid pi_orcid team_authors topic])
  end

  it "keeps an unknown signal without raising" do
    lead = lead_with(evidence: [ { signal: "grant", points: 20, details: { awards: [] } } ])

    expect(lead.headline_evidence.signal).to eq("grant")
  end

  it "copes with a missing venue, year, DOI and authors" do
    lead = lead_with(output: { venue: nil, published_year: nil, doi: nil, url: nil })

    expect(lead).to have_attributes(venue: nil, published_year: nil, doi: nil, authors: [])
    expect(lead.headline_evidence).to be_nil
  end

  it "treats an unknown kind as other" do
    expect(lead_with(output: { kind: nil }).kind).to eq("other")
  end

  it "knows when the only link is the OpenAlex record" do
    expect(fixture_lead(9002)).to be_openalex_only
    expect(fixture_lead(9001)).not_to be_openalex_only
  end

  it "parses a decision" do
    lead = lead_with(
      status: "dismissed",
      decision: {
        status: "dismissed",
        dismiss_reason: "duplicate",
        note: "Same as 9001",
        decided_by: { rams_user_id: 12, name: "Pat Manager" },
        decided_at: "2026-12-01T10:00:00Z"
      },
    )

    expect(lead.decision).to have_attributes(status: "dismissed", dismiss_reason: "duplicate", note: "Same as 9001")
    expect(lead.decision.decided_by).to have_attributes(rams_user_id: 12, name: "Pat Manager")
  end
end
