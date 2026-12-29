# frozen_string_literal: true

class VisitProjectMoveForm
  include ActiveModel::Model

  attr_reader :visit, :from_project, :project_id

  validate :to_project_exists
  validate :to_project_differs, if: :to_project
  validate :same_project_type, if: :to_project

  def initialize(visit:, project_id:)
    @visit = visit
    @from_project = visit.project
    @project_id = project_id.to_s.strip
  end

  def to_project
    return @to_project if defined?(@to_project)

    @to_project = project_id.match?(/\A\d+\z/) ? Project.find_by(id: project_id) : nil
  end

  def save(user:)
    return false unless valid?

    Visit.transaction do
      visit.project = to_project
      visit.save!(validate: false)
      create_log(record: from_project, action: "moved to project ##{to_project.id}", user: user)
      create_log(record: to_project, action: "moved from project ##{from_project.id}", user: user)
    end
    true
  end

  private

  def create_log(record:, action:, user:)
    LogForm2.create(params: { action: action, record: record, record_about: visit, user: user })
  end

  def to_project_exists
    return if to_project

    errors.add(:project_id, :not_found, project_id: project_id)
  end

  def to_project_differs
    return unless to_project == from_project

    errors.add(:project_id, :same_project)
  end

  def same_project_type
    return if to_project.project_type == from_project.project_type

    errors.add(
      :project_id,
      :different_project_type,
      project_type: I18n.t("universal.project.project_types.#{to_project.project_type}"),
      visit_project_type: I18n.t("universal.project.project_types.#{from_project.project_type}"),
    )
  end
end
