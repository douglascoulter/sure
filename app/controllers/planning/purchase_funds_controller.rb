class Planning::PurchaseFundsController < Planning::BaseController
  def show
    @fund = build_fund
    @projection = @fund.projection
    @purchases = @fund.purchases
    @series = balance_series(@projection)
    set_breadcrumbs(t(".title"))
  end

  def update
    build_fund.update(params.require(:fund).permit(:balance, :contribution, :balance_account_id, :contribution_category_id))
    redirect_to planning_purchase_fund_path, status: :see_other
  end

  private
    def build_fund
      Planning::PurchaseFund.new(Current.user, budget: current_budget)
    end

    def balance_series(projection)
      Series.from_raw_values(
        projection.rows.map { |row| { date: row.month, value: Money.new(row.balance, Current.family.currency) } }
      )
    end
end
