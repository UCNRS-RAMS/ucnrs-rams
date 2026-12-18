# frozen_string_literal: true

module PublicationLeads
  # The projects a reviewer may link a confirmed lead to (spec D6, §9.4): the
  # projects FAIR Station suggested that exist in RAMS, and any project with an
  # approved or in-review visit at the reserve, from any year. Projects that
  # chose the reserve on page 5 join once mm/proposed-projects merges (D21).
  class EligibleProjects
    VISIT_STATUSES = %w[approved in_review].freeze

    def self.visited(reserve)
      Project.where(id: Visit.where(reserve: reserve, status: VISIT_STATUSES).select(:project_id))
    end

    def self.search(reserve, query)
      projects = visited(reserve)
      return projects if query.blank?

      pattern = "%#{ActiveRecord::Base.sanitize_sql_like(query.to_s.strip)}%"
      projects.where(Project.arel_table[:title].matches(pattern))
        .or(projects.where(id: query.to_s.strip.delete_prefix("#").to_i))
    end

    def initialize(reserve:, lead:)
      @reserve = reserve
      @lead = lead
    end

    # Suggested projects that exist in RAMS, in FAIR Station's order.
    def suggested
      @suggested ||= begin
        found = Project.where(id: lead.suggested_project_ids).index_by(&:id)
        lead.suggested_project_ids.filter_map { |id| found[id] }
      end
    end

    # Suggested projects RAMS doesn't have: shown, but can't be chosen.
    def suggested_missing
      found_ids = suggested.map(&:id)
      lead.suggested_projects.reject { |project| found_ids.include?(project.rams_project_id) }
    end

    def include?(project_id)
      project_id = project_id.to_i
      suggested.any? { |project| project.id == project_id } ||
        self.class.visited(reserve).exists?(id: project_id)
    end

    private

    attr_reader :reserve, :lead
  end
end
