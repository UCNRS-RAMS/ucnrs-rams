# frozen_string_literal: true

# Shared setup for the FAIR Station publication leads on Annual Report Part 5
# (docs/specs/fair-station-publication-leads.md). Lead data lives in FAIR
# Station; RAMS only checks who may act and records decisions in the log.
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

  # Every request for leads leaves out the types this reserve doesn't review.
  def lead_page(status:, **options)
    fair_station.leads(
      reserve_id: current_reserve.id,
      status: status,
      exclude_kinds: PublicationLeads::KindGroups.excluded_kinds_at(current_reserve),
      **options,
    )
  end

  def match_id
    params[:publication_lead_match_id] || params[:match_id]
  end

  def current_tab
    VISIBLE_STATUSES.include?(params[:tab]) ? params[:tab] : "pending"
  end

  def decision
    PublicationLeadDecision.new(reserve: current_reserve, user: current_user, client: fair_station)
  end

  def index_presenter(lead_page)
    Manager::PublicationLeads::IndexPresenter.new(
      reserve: current_reserve,
      lead_page: lead_page,
      can_review: can_review_publication_leads?,
    )
  end

  # Re-renders the leads area after a decision that FAIR Station refused, so
  # the reviewer sees the lead as it now stands.
  def render_refreshed_leads(message, status:)
    flash.now[:alert] = message
    @presenter = index_presenter(lead_page(status: current_tab))
    render "manager/publication_leads/refresh", formats: [ :turbo_stream ], status: status
  rescue ExternalApis::FairStation::Unavailable
    render_unavailable_decision
  end

  def render_unavailable_decision
    flash.now[:alert] = I18n.t("manager.publication_leads.flash.unavailable")
    render turbo_stream: turbo_stream.replace("flash", partial: "shared/flash"), status: :service_unavailable
  end

  def handle_refused_decision(error)
    case error
    when ExternalApis::FairStation::AlreadyDecided
      render_refreshed_leads(already_decided_message(error.lead), status: :conflict)
    when ExternalApis::FairStation::NotFound
      render_refreshed_leads(I18n.t("manager.publication_leads.flash.not_found"), status: :not_found)
    when ExternalApis::FairStation::Unavailable
      render_unavailable_decision
    when ExternalApis::FairStation::Invalid
      render_refreshed_leads(I18n.t("manager.publication_leads.flash.invalid"), status: :unprocessable_entity)
    else
      raise error
    end
  end

  # The flash is shown with html_safe, so the name is escaped here.
  def already_decided_message(lead)
    name = lead.decision&.decided_by&.name || lead.deferral&.deferred_by&.name ||
      I18n.t("manager.publication_leads.card.someone")
    I18n.t("manager.publication_leads.flash.already_decided", name: ERB::Util.html_escape(name))
  end

  # Tabs and the empty state after a decision. FAIR Station sends fresh counts
  # with each decision; if it ever doesn't, fetch them (spec §9.1).
  def decision_presenter(result)
    counts = result.counts.presence || lead_page(status: current_tab).counts
    index_presenter(ExternalApis::FairStation::LeadPage.new(leads: [], status: current_tab, counts: counts))
  end

  def lead_presenter(lead)
    Manager::PublicationLeads::LeadPresenter.wrap([ lead ], reserve: current_reserve).first
  end
end
