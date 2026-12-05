require "rails_helper"

RSpec.describe Manager::VisitsHelper, type: :helper do
  describe "#manager_visit_link_path" do
    it "links a visit at the reserve in the URL to the full visit page" do
      reserve = create(:reserve)
      visit = create(:visit, reserve: reserve)
      without_partial_double_verification { allow(helper).to receive(:current_reserve).and_return(reserve) }

      path = helper.manager_visit_link_path(visit)

      expect(path).to eq("/manager/reserves/#{reserve.id}/visits/#{visit.id}")
    end

    it "links a visit at another reserve to the read-only summary" do
      reserve = create(:reserve)
      visit = create(:visit, reserve: create(:reserve))
      without_partial_double_verification { allow(helper).to receive(:current_reserve).and_return(reserve) }

      path = helper.manager_visit_link_path(visit)

      expect(path).to eq("/manager/reserves/#{reserve.id}/projects/#{visit.project_id}/visits/#{visit.id}")
    end
  end
end
