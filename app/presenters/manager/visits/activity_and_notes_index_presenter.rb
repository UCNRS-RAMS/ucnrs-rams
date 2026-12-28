# frozen_string_literal: true

class Manager::Visits::ActivityAndNotesIndexPresenter
  DEFAULT_PAGE_LIMIT = 10

  def initialize(visit:, logs_page: 1, notes_page: 1, reserve: nil)
    @visit = visit
    @logs_page = logs_page
    @notes_page = notes_page
    @current_reserve = reserve
  end

  attr_reader :visit, :logs_page, :notes_page, :current_reserve
  delegate_missing_to :visit

  def logs
    logs_scope.map do |record|
      Manager::Visits::LogPresenter.new(record: record, reserve: current_reserve)
    end
  end

  def notes
    notes_scope.map do |record|
      Manager::Visits::VisitNotePresenter.new(record: record)
    end
  end

  def logs_scope
    visit.logs
      .or(visit.project.logs)
      .or(Log.about_visits(visit.id))
      .includes(:user)
      .order(:id)
      .page(logs_page)
      .per(DEFAULT_PAGE_LIMIT)
  end

  def notes_scope
    visit
      .reserve_notes
      .includes(:user)
      .page(notes_page)
      .per(DEFAULT_PAGE_LIMIT)
  end
end
