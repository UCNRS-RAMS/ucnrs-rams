# frozen_string_literal: true

module Manager::VisitsHelper
  def manager_visit_link_path(visit)
    if visit.reserve_id == current_reserve.id
      manager_reserve_visit_path(current_reserve, visit.id)
    else
      manager_reserve_project_visit_path(current_reserve, visit.project_id, visit.id)
    end
  end
end
