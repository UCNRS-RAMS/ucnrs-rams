class Reserves::CalendarController < ApplicationController
  def show
    @presenter = initialize_calendar_presenter
  end

  private

  def initialize_calendar_presenter
    params[:start_date] = date_from_month_str(params[:start_date])

    Reserves::Calendar::ShowPresenter.new(
      reserve: current_reserve,
      start_date: params[:start_date],
      type: params[:type],
      status: params[:status],
    )
  end

  def date_from_month_str(date_str)
    return Date.current unless date_str.is_a?(String) && /\A\d{4}-\d{2}(?:-\d{2})?\z/.match?(date_str)

    date = Date.iso8601(date_str.size == 7 ? "#{date_str}-01" : date_str)
    # The displayed weeks and their UTC timestamps can extend into an adjacent month.
    date.between?(Date.new(1000, 2, 1), Date.new(9999, 11, 30)) ? date : Date.current
  rescue Date::Error
    Date.current
  end
end
