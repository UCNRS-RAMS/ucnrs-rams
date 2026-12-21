# frozen_string_literal: true

require "rails_helper"

RSpec.describe PublicationLeads::KindGroups do
  # FAIR Station's Output::KINDS (spec §5.1).
  let(:fair_station_kinds) do
    %w[
      article audio_visual book book_chapter conference_paper dataset dissertation event image interactive_resource
      other output_management_plan peer_review physical_object preprint report software sound standard
    ]
  end

  it "puts every FAIR Station kind in exactly one group" do
    expect(described_class::GROUPS.values.flatten).to match_array(fair_station_kinds)
  end

  it "shows every group at a reserve that hasn't chosen" do
    reserve = Reserve.new

    expect(described_class.shown_at(reserve)).to eq(%w[articles books theses datasets reports software other])
    expect(described_class.excluded_kinds_at(reserve)).to eq([])
  end

  it "expands a reserve's hidden groups into FAIR Station kinds" do
    reserve = Reserve.new(publication_lead_excluded_kinds: %w[articles software])

    expect(described_class.shown_at(reserve)).to eq(%w[books theses datasets reports other])
    expect(described_class.excluded_kinds_at(reserve)).to eq(%w[article preprint conference_paper software])
  end

  it "ignores a stored group that no longer exists" do
    reserve = Reserve.new(publication_lead_excluded_kinds: %w[posters software])

    expect(described_class.excluded_kinds_at(reserve)).to eq(%w[software])
  end
end
