require "rails_helper"

RSpec.describe VisitProjectMoveForm do
  describe "#save" do
    it "moves the visit and its visitors, amenities and invoices to a project of the same type" do
      from_project = create(:project, project_type: "Research")
      to_project = create(:project, project_type: "Research")
      visit = create(:visit, project: from_project)
      user_visit = create(:user_visit, visit: visit)
      invoice = create(:invoice, visit: visit)

      form = VisitProjectMoveForm.new(visit: visit, project_id: to_project.id.to_s)

      expect(form.save).to be(true)
      expect(visit.reload.project).to eq(to_project)
      expect(user_visit.reload.visit).to eq(visit)
      expect(invoice.reload.visit).to eq(visit)
      expect(to_project.visits).to contain_exactly(visit)
      expect(from_project.visits).to be_empty
    end

    it "moves a visit even when the visit fails its own validations" do
      from_project = create(:project, project_type: "Research")
      to_project = create(:project, project_type: "Research")
      visit = create(:visit, project: from_project)
      visit.update_columns(end_date: visit.start_date - 1.day) # rubocop:disable Rails/SkipsModelValidations

      form = VisitProjectMoveForm.new(visit: visit, project_id: to_project.id.to_s)

      expect(form.save).to be(true)
      expect(visit.reload.project).to eq(to_project)
    end

    it "refuses a project of a different type" do
      from_project = create(:project, project_type: "Research")
      to_project = create(:project, project_type: "Meeting")
      visit = create(:visit, project: from_project)

      form = VisitProjectMoveForm.new(visit: visit, project_id: to_project.id.to_s)

      expect(form.save).to be(false)
      expect(form.errors.messages_for(:project_id)).to eq(
        [ "This is a Meeting or Conference project. The visit can only move to another Research project." ],
      )
      expect(visit.reload.project).to eq(from_project)
    end

    it "refuses the visit's current project" do
      project = create(:project, project_type: "Research")
      visit = create(:visit, project: project)

      form = VisitProjectMoveForm.new(visit: visit, project_id: project.id.to_s)

      expect(form.save).to be(false)
      expect(form.errors.messages_for(:project_id)).to eq([ "The visit already belongs to this project." ])
    end

    it "refuses an id that matches no project" do
      visit = create(:visit)

      form = VisitProjectMoveForm.new(visit: visit, project_id: " 12abc ")

      expect(form.save).to be(false)
      expect(form.errors.messages_for(:project_id)).to eq([ 'No project found with ID "12abc".' ])
    end
  end
end
