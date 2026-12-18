# frozen_string_literal: true

require_relative "development_seeds"

module DevelopmentSeeds
  # Local data for the FAIR Station publication leads demo (spec §16): Quail
  # Ridge as reserve 27 with leads on, the projects the fixture suggests, a
  # reviewer and a person who can't confirm or dismiss. Run it with
  # `bin/rails dev:fair_station` after `dev:prime`.
  class FairStationLeads
    Conflict = Class.new(StandardError)

    RESERVE_ID = 27
    RESERVE_NAME = "Quail Ridge Reserve"
    # Fixed ids so they match the fixture's suggested projects. 90004 is left
    # out on purpose: a suggestion RAMS doesn't have, which can't be selected.
    FIXTURE_PROJECTS = {
      90001 => "Tick-borne allergy dynamics in large bipedal mammals",
      90002 => "Diet reconstruction from Sasquatch scat",
      90003 => "Lone star tick surveillance on oak savanna trails"
    }.freeze
    # A project at the reserve that FAIR Station doesn't suggest. Its fixed id
    # sits past 90004, so MySQL's auto-increment never hands 90004 out.
    OTHER_PROJECT = { 90010 => "Acorn woodpecker granary census" }.freeze
    PROJECTS = FIXTURE_PROJECTS.merge(OTHER_PROJECT).freeze
    REVIEWER_EMAIL = "manager@single-tree.test"
    NON_REVIEWER_EMAIL = "river@researcher.test"

    def self.call(...)
      new(...).call
    end

    def initialize(out: $stdout)
      @out = out
    end

    def call
      check_fixed_ids!
      ActiveRecord::Base.transaction do
        reserve = create_reserve
        create_personnel(reserve)
        PROJECTS.each do |id, title|
          create_visit(create_project(id, title, reserve), reserve)
        end
        reserve
      end.tap { |reserve| print_instructions(reserve) }
    end

    private

    attr_reader :out

    def check_fixed_ids!
      reserve = Reserve.find_by(id: RESERVE_ID)
      if reserve && reserve.name != RESERVE_NAME
        raise Conflict, "Reserve #{RESERVE_ID} is #{reserve.name.inspect}, not #{RESERVE_NAME.inspect}. Not changing it."
      end

      PROJECTS.each do |id, title|
        project = Project.find_by(id: id)
        next if project.nil? || project.title == title

        raise Conflict, "Project #{id} is #{project.title.inspect}, not #{title.inspect}. Not changing it."
      end
    end

    def create_reserve
      DevelopmentSeeds.record(
        Reserve,
        { id: RESERVE_ID },
        name: RESERVE_NAME,
        short_name: "Quail Ridge",
        pulldown_name: "Quail Ridge",
        address_line_1: "4100 Wantrup Road",
        address_city: "Napa",
        address_postal_code: "94558",
        address_country: Country.coded("US"),
        address_state: State.coded("CA"),
        managing_campus: managing_campus,
        research_projects_accepted: true,
        class_projects_accepted: true,
        conference_projects_accepted: false,
        public_projects_accepted: false,
        amenity_group_label_1: "Facilities",
        amenity_group_label_2: "Equipment",
        amenity_group_label_3: "Lodging",
        year_reserve_established: 0,
        latitude: 0,
        longitude: 0,
        leads_enabled: true,
      )
    end

    def managing_campus
      DevelopmentSeeds.record(
        Institution,
        { name: "University of California, Davis", city: "Davis" },
        state: State.coded("CA"),
        country: Country.coded("US"),
        institution_type: :university_of_california,
      )
    end

    def create_personnel(reserve)
      DevelopmentSeeds.record(
        ReservePersonnel,
        { reserve: reserve, user: User.find_by!(email: REVIEWER_EMAIL) },
        role: "Administrator",
        role_title: "Reserve Manager",
        email: REVIEWER_EMAIL,
        visible: true,
        review_publication_leads: true,
      )
      DevelopmentSeeds.record(
        ReservePersonnel,
        { reserve: reserve, user: User.find_by!(email: NON_REVIEWER_EMAIL) },
        role: "View Only",
        role_title: "Steward",
        email: NON_REVIEWER_EMAIL,
        visible: false,
        review_publication_leads: false,
      )
    end

    def create_project(id, title, reserve)
      principal_investigator = User.find_by!(email: "mister@moustache.test")
      project = DevelopmentSeeds.record(
        Project,
        { id: id },
        title: title,
        reserve: reserve,
        owner: principal_investigator,
        applicant: principal_investigator,
        project_type: :research,
        status: :open,
        start_date: 3.years.ago.to_date,
        end_date: 1.year.from_now.to_date,
        submitted_at: 3.years.ago,
        abstract: "Development data for the FAIR Station publication leads demo.",
        discipline: "Biology",
        method_description: "Field observation.",
        method_study_area: "Oak savanna and chaparral at Quail Ridge.",
        method_remove_organisms: false,
        method_transfer_organisms: false,
        method_study_non_native_species: false,
        method_chemicals: false,
        method_soil_disturbance: false,
        method_long_term_structures: false,
        involves_mammals: true,
        involves_reptiles: false,
        involves_amphibians: false,
        involves_fish: false,
        involves_birds: false,
        involves_plants_fungi_soil: false,
        involves_none: false,
        involves_threatened_endangered_species: false,
      )
      DevelopmentSeeds.record(
        ProjectTeamMembership,
        { project: project, user: principal_investigator },
        institution: principal_investigator.institution,
        active: true,
        user_role: principal_investigator.role,
        is_principal_investigator: true,
        can_edit_project: true,
        can_add_project_user: true,
        can_add_visit: true,
        can_receive_invoice: true,
      )
      project
    end

    def create_visit(project, reserve)
      starts_at = 1.year.ago.change(month: 4, day: 14, hour: 9)
      ends_at = starts_at + 2.days + 8.hours
      DevelopmentSeeds.record(
        Visit,
        { project: project, sign_token: "development-fair-station-#{project.id}" },
        reserve: reserve,
        user: project.owner,
        project_type: :research,
        status: :approved,
        submitted_at: starts_at - 2.months,
        policy_agreement: true,
        purpose_of_visit: "Field work for the FAIR Station leads demo.",
        start_date: starts_at.to_date,
        end_date: ends_at.to_date,
        start_time: starts_at,
        end_time: ends_at,
        starts_at: starts_at,
        ends_at: ends_at,
      )
    end

    def print_instructions(reserve)
      fiscal_year_ending = Date.current.month >= 7 ? Date.current.year + 1 : Date.current.year
      out.puts <<~TEXT
        FAIR Station leads demo data is ready at #{reserve.name} (reserve #{reserve.id}).

        Sign in at http://localhost:3000/users/sign_in (password Password1) as:
          #{REVIEWER_EMAIL}  reviewer: can confirm and dismiss
          #{NON_REVIEWER_EMAIL}     view only: can't confirm or dismiss
          admin@rams.test           super admin

        Part 5: http://localhost:3000/manager/reserves/#{reserve.id}/reports/#{fiscal_year_ending}/report_part_5
        Reset decisions: rm #{ExternalApis::FairStation::FakeClient::DEVELOPMENT_STORE_PATH.relative_path_from(Rails.root)}
      TEXT
    end
  end
end
