# frozen_string_literal: true

require "rails_helper"
require "rake"
require Rails.root.join("db/seeds/fair_station_leads")

RSpec.describe DevelopmentSeeds::FairStationLeads do
  before do
    skip_past_fixed_ids
    load Rails.root.join("db/seeds/base.rb")
    load Rails.root.join("db/seeds/development.rb")
  end

  # On a fresh database, MySQL can give the base seeds' own records reserve 27
  # or a project id from 90001 up, which the task needs. Using higher ids once
  # moves the next ids past those, and MySQL doesn't rewind them on rollback.
  # `ALTER TABLE ... AUTO_INCREMENT` would be clearer, but in MySQL it commits
  # the open transaction, which would break the rollback between examples.
  # The ids are fixed because the fixture JSON names reserve 27 and projects
  # 90001 to 90003.
  def skip_past_fixed_ids
    ActiveRecord::Base.transaction(requires_new: true) do
      create(:project, id: 90_100, reserve: create(:reserve, id: 1_000))
      raise ActiveRecord::Rollback
    end
  end

  def run_seeds
    described_class.call(out: StringIO.new)
  end

  it "creates Quail Ridge with leads on, its people, projects and visits" do
    reserve = run_seeds

    expect(reserve).to have_attributes(id: 27, name: "Quail Ridge Reserve", leads_enabled: true)
    expect(reserve.managing_campus).to be_present
    expect(Project.where(id: [ 90001, 90002, 90003 ]).pluck(:title)).to match_array(described_class::FIXTURE_PROJECTS.values)
    expect(Project.find(90010).visits.approved.where(reserve: reserve)).to exist
    expect(Visit.approved.where(reserve: reserve, project_id: [ 90001, 90002, 90003 ]).count).to eq(3)

    reviewer = reserve.personnel.find_by!(user: User.find_by!(email: described_class::REVIEWER_EMAIL))
    expect(reviewer).to have_attributes(role: "Administrator", review_publication_leads: true)
    viewer = reserve.personnel.find_by!(user: User.find_by!(email: described_class::NON_REVIEWER_EMAIL))
    expect(viewer).to have_attributes(role: "View Only", review_publication_leads: false)
  end

  it "creates every project the fixture suggests" do
    fixture = JSON.parse(file_fixture("fair_station/leads_response.json").read)
    suggested = fixture["data"].flat_map { |lead| lead["projects"] }.to_h { |p| [ p["rams_project_id"], p["title"] ] }

    expect(suggested).to eq(described_class::FIXTURE_PROJECTS)
  end

  it "can run twice without changing anything" do
    run_seeds
    counts = [ Reserve, ReservePersonnel, Project, Visit, ProjectTeamMembership, Institution ].map(&:count)

    run_seeds

    expect([ Reserve, ReservePersonnel, Project, Visit, ProjectTeamMembership, Institution ].map(&:count)).to eq(counts)
  end

  it "won't rename a different reserve 27" do
    create(:reserve, id: 27, name: "Somewhere Else")

    expect { run_seeds }.to raise_error(described_class::Conflict, /Somewhere Else/)
    expect(Reserve.find(27).name).to eq("Somewhere Else")
  end

  it "won't retitle a different project 90002" do
    create(:project, id: 90002, title: "A real project")

    expect { run_seeds }.to raise_error(described_class::Conflict, /A real project/)
  end

  it "refuses to run outside development" do
    Rake.application = Rake::Application.new
    Rake::Task.define_task(:environment)
    load Rails.root.join("lib/tasks/dev.rake")

    expect { Rake::Task["dev:fair_station"].invoke }
      .to raise_error(SystemExit).and output(/only available in development/).to_stderr
  end
end
