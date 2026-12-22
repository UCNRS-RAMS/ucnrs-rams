# frozen_string_literal: true

module PublicationLeads
  # The projects a reviewer may link a confirmed lead to (spec D6, §9.4): the
  # projects FAIR Station suggested that have a visit at the reserve, and any
  # project with an approved or in-review visit at the reserve, from any year. Projects that
  # chose the reserve on page 5 join once mm/proposed-projects merges (D21).
  class EligibleProjects
    VISIT_STATUSES = %w[approved in_review].freeze
    # Any RAMS page of a project, such as /projects/123 or
    # /manager/reserves/27/projects/123/summary.
    PROJECT_URL = %r{/projects/(\d+)}

    def self.visited(reserve)
      Project.where(id: Visit.where(reserve: reserve, status: VISIT_STATUSES).select(:project_id))
    end

    # query: part of a title, a project number, or the URL of a RAMS project page.
    def self.search(reserve, query)
      projects = visited(reserve)
      query = query.to_s.strip
      return projects if query.blank?

      id_in_url = query[PROJECT_URL, 1]
      return projects.where(id: id_in_url) if id_in_url

      pattern = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"
      by_title = projects.where(Project.arel_table[:title].matches(pattern))
      # Only a whole number is a project number, so "2024 survey" doesn't
      # also find project #2024.
      number = query.delete_prefix("#")
      number.match?(/\A\d+\z/) ? by_title.or(projects.where(id: number)) : by_title
    end

    def initialize(reserve:, lead:)
      @reserve = reserve
      @lead = lead
    end

    # Suggested projects with a visit at the reserve, in FAIR Station's order.
    # These are the ones the lead card shows.
    def suggested
      @suggested ||= begin
        found = Project.where(id: Visit.where(reserve: reserve).select(:project_id))
          .where(id: lead.suggested_project_ids).index_by(&:id)
        lead.suggested_project_ids.filter_map { |id| found[id] }
      end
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
