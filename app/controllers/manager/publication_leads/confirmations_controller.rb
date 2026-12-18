# frozen_string_literal: true

# Confirms a lead from the Part 5 modal (spec §9.4).
class Manager::PublicationLeads::ConfirmationsController < Manager::PublicationLeads::BaseController
  before_action :confirm_can_review_publication_leads!

  def new
    lead = fair_station.lead(match_id: match_id, reserve_id: current_reserve.id)
    return render_modal_alert(already_decided_message(lead), status: :conflict) unless lead.status == "pending"

    @form = PublicationLeadConfirmForm.new(reserve: current_reserve, lead: lead)
    @lead = lead_presenter(lead)
  rescue ExternalApis::FairStation::NotFound
    render_modal_alert(I18n.t("manager.publication_leads.flash.not_found"), status: :not_found)
  rescue ExternalApis::FairStation::Unavailable
    render_modal_alert(I18n.t("manager.publication_leads.flash.unavailable"), status: :service_unavailable)
  end

  def create
    lead = fair_station.lead(match_id: match_id, reserve_id: current_reserve.id)
    @form = PublicationLeadConfirmForm.new(reserve: current_reserve, lead: lead, params: confirmation_params)

    unless @form.valid?
      @lead = lead_presenter(lead)
      return render :new, formats: [ :html ], status: :unprocessable_entity
    end

    result = decision.confirm(match_id: match_id, project: @form.project, note: @form.note)
    @lead = lead_presenter(result.lead)
    @presenter = decision_presenter(result)
    flash.now[:notice] = I18n.t("manager.publication_leads.flash.confirmed")
  rescue ExternalApis::FairStation::Error => e
    handle_refused_decision(e)
  end

  private

  def confirmation_params
    params.fetch(:publication_lead_confirm_form, {}).permit(:project_choice, :other_project_id, :note)
  end

  def render_modal_alert(message, status:)
    flash.now[:alert] = message
    render partial: "modals/flash", status: status
  end

  def already_decided_message(lead)
    name = lead.decision&.decided_by&.name || lead.deferral&.deferred_by&.name
    I18n.t("manager.publication_leads.flash.already_decided", name: ERB::Util.html_escape(name))
  end
end
