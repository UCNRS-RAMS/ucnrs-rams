# frozen_string_literal: true

# The leads area on Annual Report Part 5: tabs with counts from FAIR Station,
# one page of lead cards, and paging for the decided tabs (spec §9.1).
class Manager::PublicationLeads::IndexPresenter
  TABS = %w[pending confirmed dismissed].freeze

  attr_reader :reserve, :lead_page

  delegate :status, :counts, :page, :total_pages, :previous_page, :next_page, to: :lead_page

  def initialize(reserve:, lead_page:, can_review:)
    @reserve = reserve
    @lead_page = lead_page
    @can_review = can_review
  end

  def can_review?
    @can_review
  end

  def leads
    @leads ||= lead_page.leads.map do |lead|
      Manager::PublicationLeads::LeadPresenter.new(lead, rams_project_titles: rams_project_titles)
    end
  end

  def tabs
    TABS.map do |tab|
      Tab.new(
        status: tab,
        label: I18n.t("manager.publication_leads.tabs.#{tab}", count: counts.fetch(tab, 0)),
        current: tab == status,
      )
    end
  end

  def empty_message
    I18n.t("manager.publication_leads.empty.#{status}")
  end

  # To review is never paged: FAIR Station sends at most 30 (spec §9.1).
  def paged?
    status != "pending" && total_pages.to_i > 1
  end

  Tab = Data.define(:status, :label, :current)

  private

  # Confirmed cards name the RAMS project, looked up for the whole page at once.
  def rams_project_titles
    @rams_project_titles ||= begin
      ids = lead_page.leads.filter_map { |lead| lead.decision&.rams_project_id }
      ids.any? ? Project.where(id: ids).pluck(:id, :title).to_h : {}
    end
  end
end
