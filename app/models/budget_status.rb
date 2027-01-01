# The budget lines most worth a look this month, for the dashboard: overspent
# ones first, then those closest to their limit.
class BudgetStatus
  LIMIT = 5

  attr_reader :budget

  def initialize(budget)
    @budget = budget
  end

  def set_up?
    budget.present? && budget.initialized?
  end

  def categories
    @categories ||= lines.sort_by { |line| [ line.over_budget? ? 0 : 1, -line.percent_of_budget_spent ] }.first(LIMIT)
  end

  def over_budget_categories
    @over_budget_categories ||= lines.select(&:over_budget?).sort_by(&:available_to_spend)
  end

  private
    # Top-level lines only: a parent already counts its subcategories.
    def lines
      @lines ||= if set_up?
        budget.budget_categories.select { |line| line[:category_id].present? && !line.subcategory? && line.budgeted? }
      else
        []
      end
    end
end
