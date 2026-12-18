# frozen_string_literal: true

# The project choice in the confirm modal (spec §9.4). The lead comes from
# FAIR Station, not the browser, so the suggested projects can be trusted.
class PublicationLeadConfirmForm
  include ActiveModel::Model

  RESERVE_LEVEL = "reserve"
  OTHER_PROJECT = "other"

  attr_accessor :project_choice, :other_project_id, :note
  attr_reader :reserve, :lead

  validates :project_choice, presence: true
  validate :project_is_eligible

  def initialize(reserve:, lead:, params: {})
    @reserve = reserve
    @lead = lead
    @project_choice = default_project_choice
    super(params)
  end

  def eligible_projects
    @eligible_projects ||= PublicationLeads::EligibleProjects.new(reserve: reserve, lead: lead)
  end

  # nil means a reserve-level confirmation.
  def project
    return nil if chosen_project_id.blank?

    Project.find_by(id: chosen_project_id)
  end

  def other_project_title
    Project.find_by(id: other_project_id)&.title if other_project_id.present?
  end

  private

  def chosen_project_id
    case project_choice
    when RESERVE_LEVEL then nil
    when OTHER_PROJECT then other_project_id
    else project_choice
    end
  end

  def default_project_choice
    suggested_ids = eligible_projects.suggested.map(&:id)
    headline_project_id = lead.headline_evidence&.rams_project_id
    choice = suggested_ids.include?(headline_project_id) ? headline_project_id : suggested_ids.first
    choice&.to_s || RESERVE_LEVEL
  end

  def project_is_eligible
    return if project_choice.blank? || project_choice == RESERVE_LEVEL

    if chosen_project_id.blank?
      errors.add(:other_project_id, :blank)
    elsif !eligible_projects.include?(chosen_project_id)
      errors.add(:project_choice, :ineligible)
    end
  end
end
