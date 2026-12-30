class Planning::LayoffsController < Planning::BaseController
  CHART_INDEFINITE_MONTHS = 24

  def show
    @plan = build_plan
    @runway = @plan.runway
    @series = drawdown_series(@runway)
    set_breadcrumbs(t(".title"))
  end

  def update
    build_plan.update(layoff_params)
    redirect_to planning_layoff_path, status: :see_other
  end

  private
    def build_plan
      Planning::LayoffPlan.new(Current.user, budget: current_budget)
    end

    def layoff_params
      params.require(:layoff).permit(
        *Planning::LayoffPlan::LEVERS, *Planning::LayoffPlan::AMOUNTS,
        :unemployment_months, :cut_discretionary, :cut_needs, :preset, :spending_source,
        account_ids: [], buckets: {}
      )
    end

    def drawdown_series(runway)
      month_count = runway.indefinite? ? CHART_INDEFINITE_MONTHS : [ 8, runway.months.ceil + 2 ].max
      start = Date.current.beginning_of_month

      Series.from_raw_values(
        runway.balances(month_count).each_with_index.map do |balance, index|
          { date: start >> index, value: Money.new(balance, Current.family.currency) }
        end
      )
    end
end
