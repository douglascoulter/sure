# Money the sinking fund put towards a budget period: transfers from the fund
# account into a spending account, plus spending paid straight from the fund.
# Money going into the fund is saving outside the budget, so it never reduces
# the figure.
class Budget::SinkingFundDraw
  SAVING_SUBTYPES = %w[savings cd money_market].freeze

  # Transfer outflows that budgets already count as spending.
  SPENDING_TRANSFER_KINDS = %w[loan_payment investment_contribution].freeze

  def initialize(budget)
    @budget = budget
  end

  # The account chosen on the Big purchases page, by the budget's owner for a
  # personal budget and by the viewer for the household one.
  def account
    return @account if defined?(@account)

    user = budget.user || budget.current_user
    @account = user && Planning::PurchaseFund.new(user, budget: budget).account
  end

  def amount
    return 0.to_d unless account

    outflows.sum(0.to_d) { |transaction| draws?(transaction) ? converted(transaction.entry) : 0 }
  end

  private
    attr_reader :budget

    def outflows
      @outflows ||= budget.family.transactions.visible.excluding_pending.in_period(budget.period)
        .merge(Entry.excluding_scheduled)
        .where(entries: { account_id: account.id, excluded: false })
        .where("entries.amount > 0")
        .includes(:entry, transfer_as_outflow: { inflow_transaction: { entry: :account } })
        .to_a
    end

    def draws?(transaction)
      destination = transaction.transfer_as_outflow&.inflow_transaction&.entry&.account
      return counted_as_spending?(transaction) unless destination

      spending_account?(destination) ||
        (SPENDING_TRANSFER_KINDS.include?(transaction.kind) && counted_as_spending?(transaction))
    end

    def spending_account?(destination)
      return false unless budget.reporting_account_ids.nil? || budget.reporting_account_ids.include?(destination.id)

      destination.credit_card? || (destination.depository? && !SAVING_SUBTYPES.include?(destination.subtype))
    end

    def counted_as_spending?(transaction)
      @spending_ids ||= budget.reportable_transactions.where(id: outflows.map(&:id)).ids.to_set
      @spending_ids.include?(transaction.id)
    end

    def converted(entry)
      Money.new(entry.amount, entry.currency).exchange_to(budget.currency, date: entry.date).amount
    rescue Money::ConversionError
      0.to_d
    end
end
