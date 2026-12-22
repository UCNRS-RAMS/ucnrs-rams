# frozen_string_literal: true

class Manager::PublicationLeadsController < Manager::PublicationLeads::BaseController
  PROJECT_OPTION_LIMIT = 20

  def index
    status = VISIBLE_STATUSES.include?(params[:status]) ? params[:status] : "pending"
    @presenter = index_presenter(lead_page(status: status, page: params[:page] || 1))
  rescue ExternalApis::FairStation::Unavailable
    render :unavailable, status: :service_unavailable
  end

  def project_options
    @projects = PublicationLeads::EligibleProjects
      .search(current_reserve, params[:q])
      .order(:title)
      .limit(PROJECT_OPTION_LIMIT)
    render layout: false
  end
end
