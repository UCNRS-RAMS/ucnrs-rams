# frozen_string_literal: true

# Which types of output the reserve reviews on Annual Report Part 5, for
# reserves with publication leads turned on
# (docs/specs/fair-station-publication-leads.md §9.6).
class Manager::ReserveInfo::PublicationsController < Manager::ApplicationController
  before_action :authenticate_user!
  before_action :confirm_current_reserve_manager!, unless: -> { super_admin? }
  before_action :is_administrator!, only: [ :update ], unless: -> { super_admin? }
  before_action :require_leads_enabled!

  helper_method :can_edit?

  layout "manager"

  def edit
    @form = PublicationLeadSettingsForm.new(reserve: current_reserve, user: current_user)
  end

  def update
    @form = PublicationLeadSettingsForm.new(reserve: current_reserve, user: current_user, params: settings_params)
    return render :edit, status: :unprocessable_entity unless @form.save

    flash[:notice] = t(".saved")
    redirect_to edit_manager_reserve_reserve_info_publications_path(current_reserve), status: :see_other
  end

  private

  # Mirrors the is_administrator! guard on update, so the page can grey out
  # the form for staff who can view it but not change it.
  def can_edit?
    super_admin? || current_reserve.personnel.role(current_user) == "Administrator"
  end

  def require_leads_enabled!
    head :not_found unless current_reserve.leads_enabled?
  end

  def settings_params
    params.fetch(:publication_lead_settings_form, {}).permit(kind_groups: [])
  end
end
