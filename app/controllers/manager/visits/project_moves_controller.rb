class Manager::Visits::ProjectMovesController < Manager::ApplicationController
  include VisitScopedToReserve

  before_action :authenticate_user!
  before_action :confirm_current_reserve_manager!, unless: -> { super_admin? }
  before_action :confirm_visit_in_reserve!

  layout "manager"

  def edit
    form = VisitProjectMoveForm.new(visit: visit, project_id: nil)
    @presenter = Manager::Visits::ProjectMovePresenter.new(form: form)
  end

  def confirm
    form = VisitProjectMoveForm.new(visit: visit, project_id: project_id)
    form.validate
    @presenter = Manager::Visits::ProjectMovePresenter.new(form: form)
  end

  def update
    form = VisitProjectMoveForm.new(visit: visit, project_id: project_id)

    if form.save(user: current_user)
      flash[:notice] = I18n.t(
        "manager.visits.project_moves.update.moved",
        visit_id: visit.id,
        project_title: form.to_project.title,
      )
    else
      flash[:alert] = form.errors.messages_for(:project_id).to_sentence
    end
    redirect_to manager_reserve_visit_path(current_reserve, visit, selected_tab: "project_move"), status: :see_other
  end

  private

  def visit
    @visit ||= Visit.find(params.require(:visit_id))
  end

  def project_id
    params.permit(:project_id)[:project_id]
  end
end
