# frozen_string_literal: true

# Shared setup for the FAIR Station publication leads on Annual Report Part 5
# (docs/specs/fair-station-publication-leads.md). Lead data lives in FAIR
# Station.
class Manager::PublicationLeads::BaseController < Manager::ApplicationController
  VISIBLE_STATUSES = Manager::PublicationLeads::IndexPresenter::TABS

  before_action :authenticate_user!
  before_action :confirm_current_reserve_manager!, unless: -> { super_admin? }
  before_action :require_leads_enabled!

  private

  def require_leads_enabled!
    head :not_found unless current_reserve&.leads_enabled?
  end

  def fair_station
    @fair_station ||= ExternalApis::FairStation.client
  end

  def lead_page(status:, **options)
    fair_station.leads(reserve_id: current_reserve.id, status: status, **options)
  end

  def index_presenter(lead_page)
    Manager::PublicationLeads::IndexPresenter.new(
      reserve: current_reserve,
      lead_page: lead_page,
    )
  end
end
