class Manager::ApplicationController < ApplicationController
  helper_method :can_review_publication_leads?

  def confirm_current_reserve_manager!
    return true if current_user.manager_of_reserve?(current_reserve)

    respond_to_modal_turbo_frame(flash_msg: I18n.translate("manager.not_a_manager_of_reserve"))
  end

  def is_administrator_or_accountant!
    return true if current_reserve.personnel.role(current_user).in? ["Administrator", "Accountant"]

    respond_to_modal_turbo_frame(flash_msg: I18n.translate("manager.not_authorize"))
  end

  # Super admins, and reserve personnel given the review flag on Staff and
  # Notifications, can confirm and dismiss FAIR Station publication leads.
  def can_review_publication_leads?
    return true if super_admin?

    @can_review_publication_leads ||=
      current_reserve.personnel.exists?(user: current_user, review_publication_leads: true)
  end

  def confirm_can_review_publication_leads!
    return true if can_review_publication_leads?

    message = I18n.translate("manager.not_a_publication_lead_reviewer")
    if request.format.turbo_stream?
      flash.now[:alert] = message
      render turbo_stream: turbo_stream.replace("flash", partial: "shared/flash"), status: :forbidden
    else
      respond_to_modal_turbo_frame(flash_msg: message)
    end
  end

  # An Administrator in the reserve's personnel. Being a super admin doesn't
  # count on its own.
  def reserve_administrator?
    current_reserve.personnel.role(current_user) == "Administrator"
  end

  def is_administrator!
    return true if reserve_administrator?

    respond_to_modal_turbo_frame(flash_msg: I18n.translate("manager.not_reserve_administrator"))
  end
end
