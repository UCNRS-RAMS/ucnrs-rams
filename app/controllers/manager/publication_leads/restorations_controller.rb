# frozen_string_literal: true

# Sends a dismissed lead back to To review: Undo on the dismissed panel, or
# Restore on the Dismissed tab (spec §9.5).
class Manager::PublicationLeads::RestorationsController < Manager::PublicationLeads::BaseController
  before_action :confirm_can_review_publication_leads!

  def create
    result = decision.restore(match_id: match_id)
    @lead = lead_presenter(result.lead)
    @presenter = decision_presenter(result)
    flash.now[:notice] = I18n.t("manager.publication_leads.flash.restored") if current_tab == "dismissed"
  rescue ExternalApis::FairStation::Error => e
    handle_refused_decision(e)
  end
end
