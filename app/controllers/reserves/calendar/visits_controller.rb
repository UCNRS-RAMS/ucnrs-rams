class Reserves::Calendar::VisitsController < ApplicationController

  def index
    date = calendar_date
    return head :bad_request unless date

    @presenter = Reserves::Calendar::VisitsIndexPresenter.new(
      reserve: current_reserve,
      page: page_number,
      filter: filter(date),
    )
  end

  def show
    @presenter = Reserves::Calendar::VisitShowPresenter.new(visit: visit)
  end

  private

  def page_number
    params[:page]
  end

  def visit
    @visit ||= Visit.find(params[:id])
  end

  def calendar_date
    date = params[:date]
    Time.zone.parse(date) if date.is_a?(String)
  rescue ArgumentError
    nil
  end

  def filter(date)
    {
      date_begin: date.beginning_of_day,
      date_end: date.end_of_day,
      visit_status: params[:status] == "all" ? nil : params[:status],
    }
  end
end
