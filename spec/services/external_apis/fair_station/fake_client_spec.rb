# frozen_string_literal: true

require "rails_helper"

RSpec.describe ExternalApis::FairStation::FakeClient do
  let(:client) { described_class.new(store: described_class::MemoryStore.new) }
  let(:user) { build_stubbed(:user, first_name: "Pat", last_name: "Manager") }

  def decide(match_id, status, **options)
    client.decide(match_id: match_id, reserve_id: 27, status: status, user: user, **options)
  end

  it "returns the fixture's pending leads ordered by score" do
    page = client.leads(reserve_id: 27, status: "pending")

    expect(page.leads.map(&:match_id)).to eq([ 9001, 9007, 9003, 9004, 9006, 9008, 9002, 9005 ])
    expect(page.counts).to eq("pending" => 8, "deferred" => 0, "confirmed" => 0, "dismissed" => 0)
  end

  it "leaves excluded kinds out of pending and its count" do
    page = client.leads(reserve_id: 27, status: "pending", exclude_kinds: %w[article preprint])

    expect(page.leads.map(&:kind)).not_to include("article", "preprint")
    expect(page.counts["pending"]).to eq(4)
  end

  it "finds one lead, and raises NotFound for an unknown one" do
    expect(client.lead(match_id: "9003", reserve_id: 27).title).to start_with("Red meat, red flags")
    expect { client.lead(match_id: 1, reserve_id: 27) }.to raise_error(ExternalApis::FairStation::NotFound)
  end

  it "confirms a lead and returns fresh counts" do
    result = decide(9001, "confirmed", project_id: 90001, note: "Wren's paper")

    expect(result.lead.status).to eq("confirmed")
    expect(result.lead.decision).to have_attributes(rams_project_id: 90001, note: "Wren's paper")
    expect(result.lead.decision.decided_by).to have_attributes(rams_user_id: user.id, name: "Pat Manager")
    expect(result.counts).to include("pending" => 7, "confirmed" => 1)
    expect(client.leads(reserve_id: 27, status: "confirmed").leads.map(&:match_id)).to eq([ 9001 ])
  end

  it "won't change a confirmed lead" do
    decide(9001, "confirmed")

    expect { decide(9001, "dismissed") }.to raise_error(ExternalApis::FairStation::AlreadyDecided) { |error|
      expect(error.lead.decision.decided_by.name).to eq("Pat Manager")
    }
    expect { decide(9001, "pending") }.to raise_error(ExternalApis::FairStation::AlreadyDecided)
  end

  it "dismisses, then records a reason without changing who dismissed it" do
    decide(9002, "dismissed")
    later_user = build_stubbed(:user, first_name: "Sam", last_name: "Other")

    result = client.decide(match_id: 9002, reserve_id: 27, status: "dismissed", user: later_user,
      dismiss_reason: "other", note: "Not ours")

    expect(result.lead.decision).to have_attributes(dismiss_reason: "other", note: "Not ours")
    expect(result.lead.decision.decided_by.name).to eq("Pat Manager")
  end

  it "rejects an unknown dismiss reason" do
    expect { decide(9002, "dismissed", dismiss_reason: "boring") }
      .to raise_error(ExternalApis::FairStation::Invalid)
  end

  it "restores a dismissed lead to pending" do
    decide(9002, "dismissed")

    result = decide(9002, "pending")

    expect(result.lead).to have_attributes(status: "pending", decision: nil)
    expect(result.counts).to include("pending" => 8, "dismissed" => 0)
  end

  it "defers outside the pending list, then sends it back" do
    decide(9004, "deferred", note: "Pat, can you check?")

    deferred = client.leads(reserve_id: 27, status: "deferred")
    expect(deferred.leads.map(&:match_id)).to eq([ 9004 ])
    expect(deferred.leads.first.deferral.note).to eq("Pat, can you check?")
    expect(deferred.counts).to include("pending" => 7, "deferred" => 1)

    expect(decide(9004, "pending").lead.status).to eq("pending")
  end

  it "keeps decisions separate for each reserve" do
    decide(9001, "confirmed")

    expect(client.lead(match_id: 9001, reserve_id: 6).status).to eq("pending")
  end

  it "keeps development decisions in a file" do
    path = Rails.root.join("tmp/fair_station_fake_client_spec_#{SecureRandom.hex(4)}.json")
    file_client = described_class.new(store: described_class::FileStore.new(path))

    file_client.decide(match_id: 9001, reserve_id: 27, status: "confirmed", user: user)

    reloaded = described_class.new(store: described_class::FileStore.new(path))
    expect(reloaded.lead(match_id: 9001, reserve_id: 27).status).to eq("confirmed")
  ensure
    FileUtils.rm_f(path)
  end
end
