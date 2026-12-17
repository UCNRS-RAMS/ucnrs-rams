# frozen_string_literal: true

class Manager::Visits::ProjectMovePresenter
  def initialize(form:)
    @form = form
  end

  attr_reader :form

  delegate :visit, :from_project, :to_project, :project_id, to: :form

  delegate :id, to: :visit, prefix: true

  delegate :reserve_id, to: :visit

  def visit_reserve_name
    visit.reserve.name
  end

  def visit_date_range
    DateRangePresenter.new(start_date: visit.starts_at, end_date: visit.ends_at)
      .value("date_range.different_years")
  end

  def visit_status
    visit.status&.humanize
  end

  def project_type_name
    I18n.t("universal.project.project_types.#{from_project.project_type}")
  end

  # Same presenter the manager project index uses for its rows.
  def from_project_row
    ProjectPresenter.new(project: from_project)
  end

  def project_label(project)
    "##{project.id} #{project.title}"
  end

  def error_messages
    form.errors.messages_for(:project_id)
  end

  def valid?
    error_messages.empty?
  end

  # Visitors stay on the visit after the move, even when they are not on the
  # destination project's team.
  def visitors_not_on_destination_team
    team_user_ids = to_project.team_memberships.is_active.pluck(:user_id)
    visit.visitors.where.not(id: team_user_ids).distinct.map(&:full_name).sort
  end
end
