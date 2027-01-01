# What the dashboard asks the user to act on: overspent budget lines, bills
# that are late or due within a week, and transactions without a category.
class AttentionList
  OVER_BUDGET_LIMIT = 2
  BILL_LIMIT = 3
  BILL_WINDOW = 7.days

  attr_reader :uncategorized_count

  # +include_bills+ is false when the user has no Bills pages to act on.
  def initialize(budget_status:, uncategorized_count:, user:, include_bills:)
    @budget_status = budget_status
    @uncategorized_count = uncategorized_count
    @user = user
    @include_bills = include_bills
  end

  def over_budget
    budget_status.over_budget_categories.first(OVER_BUDGET_LIMIT)
  end

  def more_over_budget_count
    budget_status.over_budget_categories.size - over_budget.size
  end

  def bills
    open_bills.first(BILL_LIMIT)
  end

  def more_bills_count
    open_bills.size - bills.size
  end

  def count
    budget_status.over_budget_categories.size + open_bills.size + (uncategorized_count.positive? ? 1 : 0)
  end

  def empty?
    count.zero?
  end

  private
    attr_reader :budget_status, :user, :include_bills

    def open_bills
      @open_bills ||= include_bills ? due_bills : []
    end

    def due_bills
      family = user.family
      series = family.recurring_transactions.where(status: "active").obligations(%w[CreditCard Loan]).accessible_by(user)

      family.recurring_occurrences
        .open_status
        .where(recurring_transaction_id: series.select(:id))
        .where("#{RecurringOccurrence::EFFECTIVE_DUE_ON_SQL} <= ?", Date.current + BILL_WINDOW)
        .includes(recurring_transaction: :merchant)
        .to_a
        .sort_by(&:effective_due_on)
    end
end
