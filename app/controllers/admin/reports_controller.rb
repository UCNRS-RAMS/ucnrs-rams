class Admin::ReportsController < Admin::ApplicationController
  def index
    @presenter = Admin::ReportsIndexPresenter.new(
      fiscal_year_ending: params[:fiscal_year_ending],
    )
  end
end
