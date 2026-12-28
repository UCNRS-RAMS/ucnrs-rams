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

      expect(form.save(user: create(:user))).to be(true)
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

      expect(form.save(user: create(:user))).to be(true)
      expect(visit.reload.project).to eq(to_project)
    end

    it "logs the move on both projects and leaves the visit's earlier logs on the old one" do
      from_project = create(:project, project_type: "Research")
      to_project = create(:project, project_type: "Research")
      visit = create(:visit, project: from_project)
      manager = create(:user)
      created_log = create(:log, record: from_project, record_about: visit, action: "created")

      VisitProjectMoveForm.new(visit: visit, project_id: to_project.id.to_s).save(user: manager)

      expect(from_project.logs.order(:id).pluck(:action)).to eq([ "created", "moved to project ##{to_project.id}" ])
      expect(to_project.logs.pluck(:action)).to eq([ "moved from project ##{from_project.id}" ])
      expect(created_log.reload.record).to eq(from_project)
      expect(to_project.logs.first).to have_attributes(record_about: visit, user: manager)
    end

    it "refuses a project of a different type" do
      from_project = create(:project, project_type: "Research")
      to_project = create(:project, project_type: "Meeting")
      visit = create(:visit, project: from_project)

      form = VisitProjectMoveForm.new(visit: visit, project_id: to_project.id.to_s)

      expect(form.save(user: create(:user))).to be(false)
      expect(form.errors.messages_for(:project_id)).to eq(
        [ "This is a Meeting or Conference project. The visit can only move to another Research project." ],
      )
      expect(visit.reload.project).to eq(from_project)
      expect(Log.where(record_about: visit)).to be_empty
    end

    it "refuses the visit's current project" do
      project = create(:project, project_type: "Research")
      visit = create(:visit, project: project)

      form = VisitProjectMoveForm.new(visit: visit, project_id: project.id.to_s)

      expect(form.save(user: create(:user))).to be(false)
      expect(form.errors.messages_for(:project_id)).to eq([ "The visit already belongs to this project." ])
    end

    it "refuses an id that matches no project" do
      visit = create(:visit)

      form = VisitProjectMoveForm.new(visit: visit, project_id: " 12abc ")

      expect(form.save(user: create(:user))).to be(false)
      expect(form.errors.messages_for(:project_id)).to eq([ 'No project found with ID "12abc".' ])
    end
  end
end
