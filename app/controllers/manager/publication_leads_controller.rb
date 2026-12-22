# frozen_string_literal: true

class Manager::PublicationLeadsController < Manager::PublicationLeads::BaseController
  def index
    status = VISIBLE_STATUSES.include?(params[:status]) ? params[:status] : "pending"
    @presenter = index_presenter(lead_page(status: status, page: params[:page] || 1))
  rescue ExternalApis::FairStation::Unavailable
    render :unavailable, status: :service_unavailable
  end
end
