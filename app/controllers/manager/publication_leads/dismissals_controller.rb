# frozen_string_literal: true

# Dismisses a lead straight away, then takes an optional reason from the
# inline panel that replaces the card (spec §9.5, D7).
class Manager::PublicationLeads::DismissalsController < Manager::PublicationLeads::BaseController
  before_action :confirm_can_review_publication_leads!

  def create
    result = decision.dismiss(match_id: match_id)
    @lead = lead_presenter(result.lead)
    @presenter = decision_presenter(result)
  rescue ExternalApis::FairStation::Error => e
    handle_refused_decision(e)
  end

  def update
    result = decision.record_dismiss_reason(match_id: match_id, reason: params[:dismiss_reason], note: params[:note])
    @lead = lead_presenter(result.lead)
    flash.now[:notice] = I18n.t("manager.publication_leads.flash.reason_saved")
  rescue ExternalApis::FairStation::Error => e
    handle_refused_decision(e)
  end
end
