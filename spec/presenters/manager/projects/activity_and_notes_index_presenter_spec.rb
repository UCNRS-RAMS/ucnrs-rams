require "rails_helper"

RSpec.describe Manager::Projects::ActivityAndNotesIndexPresenter do
  let(:user) { create(:user, :confirmed) }
  let(:reserve) { create(:reserve) }
  let(:project) { create(:project, reserve: reserve) }
  let(:presenter) { Manager::Projects::ActivityAndNotesIndexPresenter.new(project: project) }

  describe "#logs_scope" do
    it "should return the logs array for project and its visits" do
      log1 = project.logs.create(user: user, reserve_id: reserve.id)
      log2 = project.logs.create(user: user, reserve_id: reserve.id)

      expect(presenter.logs_scope).to eq([log1, log2])
    end

    it "shows a moved visit's earlier logs on both the old and the new project" do
      from_project = create(:project, project_type: "Research")
      to_project = create(:project, project_type: "Research")
      visit = create(:visit, project: from_project)
      other_visit = create(:visit, project: from_project)
      created_log = create(:log, record: from_project, record_about: visit, action: "created")
      other_log = create(:log, record: from_project, record_about: other_visit, action: "created")

      VisitProjectMoveForm.new(visit: visit, project_id: to_project.id).save(user: create(:user))
      old_logs = Manager::Projects::ActivityAndNotesIndexPresenter.new(project: from_project.reload).logs_scope
      new_logs = Manager::Projects::ActivityAndNotesIndexPresenter.new(project: to_project.reload).logs_scope

      expect(old_logs.pluck(:action)).to eq([ "created", "created", "moved to project ##{to_project.id}" ])
      expect(new_logs.first).to eq(created_log)
      expect(new_logs.last.action).to eq("moved from project ##{from_project.id}")
      expect(new_logs).not_to include(other_log)
    end
  end

  describe "#notes_scope" do
    it "should return the reserve_notes for project and its visits" do
      note1 = project.reserve_notes.create(user: user, reserve_id: reserve.id)
      note2 = project.reserve_notes.create(user: user, reserve_id: reserve.id)

      expect(presenter.notes_scope).to eq([note1, note2])
    end
  end

  describe "#logs" do
    it "should return an array of activity_presenters" do
      log1 = project.logs.create(user: user, reserve_id: reserve.id)
      log2 = project.logs.create(user: user, reserve_id: reserve.id)

      expect(presenter.logs.map(&:id)).to eq([log1.id, log2.id])
    end
  end

  describe "#notes" do
    it "should return the reserve_notes for project and its visits" do
      note1 = project.reserve_notes.create(user: user, reserve_id: reserve.id)
      note2 = project.reserve_notes.create(user: user, reserve_id: reserve.id)

      expect(presenter.notes.map(&:id)).to eq([note1.id, note2.id])
    end
  end
end
