class Manager::ReportsController < Manager::ApplicationController
  require "csv"

  include ReportQueries

  before_action :authenticate_user!
  before_action :confirm_current_reserve_manager!, unless: -> { super_admin? }
  before_action :is_administrator!, only: [:update]

  helper_method :can_sign_off?

  layout "manager"

  FISCAL_MONTH_BEGIN = 7
  FISCAL_DAY_BEGIN = 1
  FISCAL_MONTH_END = 6
  FISCAL_DAY_END = 30

  def show
    @presenter = Manager::Reports::ShowPresenter.new(
      annual_report: annual_report,
    )
  end

  def report_part_1
    form = AnnualReportForm.new(annual_report: annual_report)
    @presenter = Manager::Reports::ReportPart1Presenter.new(
      form: form,
      report_part1_data: query_part_1(
        current_reserve,
        report_start_date,
        report_stop_date,
      ),
    )

    respond_to do |format|
      format.html
      format.pdf do
        render pdf: "annual_report_#{current_reserve.name.downcase.tr(' ', '_')}_part_1",
          disposition: "inline",
          layout: "pdf",
          orientation: "landscape",
          show_as_html: params[:debug].present?
      end

      format.csv do
        filename = "annual_report_#{current_reserve.name.downcase.tr(' ', '_')}_part_1"
        response.headers["Content-Type"] = "text/csv"
        response.headers["Content-Disposition"] = "attachment; filename=#{filename}.csv"
        render layout: nil
      end
    end
  end

  def report_part_2
    form = AnnualReportForm.new(annual_report: annual_report)
    @presenter = Manager::Reports::ReportPart2Presenter.new(
      form: form,
    )

    respond_to do |format|
      format.html
      format.pdf do
        render pdf: "annual_report_#{current_reserve.name.downcase.tr(' ', '_')}_part_2",
          disposition: "inline",
          layout: "pdf",
          show_as_html: params[:debug].present?
      end

      format.csv do
        filename = "annual_report_#{current_reserve.name.downcase.tr(' ', '_')}_part_2"
        response.headers["Content-Type"] = "text/csv"
        response.headers["Content-Disposition"] = "attachment; filename=#{filename}.csv"
        render layout: nil
      end
    end
  end

  def report_part_3
    form = AnnualReportForm.new(annual_report: annual_report)
    @presenter = Manager::Reports::ReportPart3Presenter.new(
      form: form,
    )

    respond_to do |format|
      format.html
      format.csv do
        filename = "annual_report_#{current_reserve.name.downcase.tr(' ', '_')}_part_3"
        response.headers["Content-Type"] = "text/csv"
        response.headers["Content-Disposition"] = "attachment; filename=#{filename}.csv"
        render layout: nil
      end
    end
  end

  def report_part_4
    form = AnnualReportForm.new(annual_report: annual_report)
    @presenter = Manager::Reports::ReportPart4Presenter.new(
      form: form,
    )

    respond_to do |format|
      format.html
      format.csv do
        filename = "annual_report_#{current_reserve.name.downcase.tr(' ', '_')}_part_4"
        response.headers["Content-Type"] = "text/csv"
        response.headers["Content-Disposition"] = "attachment; filename=#{filename}.csv"
        render layout: nil
      end
    end
  end

  def report_part_5
    form = AnnualReportForm.new(annual_report: annual_report)
    @presenter = Manager::Reports::ReportPart5Presenter.new(
      form: form,
    )
  end

  def report_part_6
    form = AnnualReportForm.new(annual_report: annual_report)
    @presenter = Manager::Reports::ReportPart6Presenter.new(
      form: form,
    )
  end

  def report_part_7
    form = AnnualReportForm.new(annual_report: annual_report)
    @presenter = Manager::Reports::ReportPart7Presenter.new(
      form: form,
    )
  end

  def report_part_8
    form = AnnualReportForm.new(annual_report: annual_report)
    @presenter = Manager::Reports::ReportPart8Presenter.new(
      form: form,
    )

    respond_to do |format|
      format.html
      format.csv do
        filename = "annual_report_#{current_reserve.name.downcase.tr(' ', '_')}_part_8"
        response.headers["Content-Type"] = "text/csv"
        response.headers["Content-Disposition"] = "attachment; filename=#{filename}.csv"
        render layout: nil
      end
    end
  end

  def report_part_9
    form = AnnualReportForm.new(annual_report: annual_report)
    @presenter = Manager::Reports::ReportPart9Presenter.new(
      form: form,
    )

    respond_to do |format|
      format.html
      format.csv do
        filename = "annual_report_#{current_reserve.name.downcase.tr(' ', '_')}_part_9"
        response.headers["Content-Type"] = "text/csv"
        response.headers["Content-Disposition"] = "attachment; filename=#{filename}.csv"
        render layout: nil
      end
    end
  end

  def update
    form = AnnualReportForm.new(
      annual_report: annual_report,
      params: report_params,
    )

    if form.save
      flash[:notice] = t(".flash.report_updated_success")
    else
      flash[:alert] = t(".flash.cannot_update_report")
    end

    redirect_back(
      fallback_location: manager_reserve_report_path(
        current_reserve,
        annual_report.fiscal_year_ending,
      ),
    )
  end

  private

  # Signing off saves through update, which is_administrator! guards for
  # super admins too, so only an Administrator at the reserve gets the button.
  # Reserve Info -> Publications lets super admins in because its guard skips
  # them; this one has always applied to everyone.
  def can_sign_off?
    reserve_administrator?
  end

  def annual_report
    AnnualReport
      .where(reserve: current_reserve, fiscal_year_ending: fiscal_year_end)
      .first_or_initialize
  end

  def fiscal_year_end
    params[:id].to_i || Date.current.year
  end

  def report_start_date
    Date.new(fiscal_year_end - 1, FISCAL_MONTH_BEGIN, FISCAL_DAY_BEGIN)
  end

  def report_stop_date
    Date.new(fiscal_year_end, FISCAL_MONTH_END, FISCAL_DAY_END)
  end

  def report_params
    params.require(:annual_report).permit(
      :part_5_publications,
      :part_6_narrative,
      :part_7_campus_committee,
      :part_1_approved,
      :part_2_approved,
      :part_3_approved,
      :part_4_approved,
      :part_5_approved,
      :part_6_approved,
      :part_7_approved,
      :part_6_narrative_file,
    )
  end
end
