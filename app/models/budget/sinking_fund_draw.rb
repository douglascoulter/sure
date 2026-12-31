# Money the sinking fund put towards a budget period: what it sent to a spending
# account, plus spending paid straight from the fund. Money going into the fund
# is saving outside the budget, so it never reduces the figure.
#
# Money sent is a linked transfer, or else a withdrawal from the fund and a
# deposit of the same amount into a spending account a few days apart. The
# fund's side may be excluded from budgets; it still pairs.
class Budget::SinkingFundDraw
  MATCH_DAYS = 4
  SAVING_SUBTYPES = %w[savings cd money_market].freeze

  # Kinds a withdrawal or deposit can have when the two were never linked.
  UNLINKED_KINDS = %w[standard funds_movement cc_payment].freeze

  # Transfer outflows that budgets already count as spending.
  SPENDING_TRANSFER_KINDS = %w[loan_payment investment_contribution].freeze

  Move = Data.define(:withdrawal, :deposit)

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

  # Money sent counts in the month the deposit arrives.
  def amount
    return 0.to_d unless account

    arrivals = moves.map(&:deposit).select { |deposit| in_period?(deposit) }

    (arrivals + direct_spending).sum(0.to_d) { |transaction| converted(transaction.entry) }
  end

  # What category totals count of the fund's side of money sent, and of the
  # deposits, by top-level category key.
  def moved_out
    @moved_out ||= by_category(moves.map(&:withdrawal))
  end

  def moved_in
    @moved_in ||= by_category(moves.map(&:deposit))
  end

  private
    attr_reader :budget

    def moves
      return [] unless account

      @moves ||= linked_moves + matched_moves
    end

    def withdrawals
      @withdrawals ||= nearby_transactions([ account.id ])
        .where("entries.amount > 0")
        .includes(:category, entry: :account, transfer_as_outflow: { inflow_transaction: [ :category, { entry: :account } ] })
        .to_a
    end

    def linked_moves
      withdrawals.filter_map do |withdrawal|
        deposit = withdrawal.transfer_as_outflow&.inflow_transaction
        next unless deposit&.entry && spending_account_ids.include?(deposit.entry.account_id)

        Move.new(withdrawal:, deposit:)
      end
    end

    # Closest dates pair first, and a deposit after the withdrawal before one
    # ahead of it. Each side pairs once.
    def matched_moves
      unlinked = withdrawals.select do |withdrawal|
        withdrawal.transfer_as_outflow.nil? && UNLINKED_KINDS.include?(withdrawal.kind)
      end

      deposits = unlinked_deposits.group_by { |deposit| [ -deposit.entry.amount, deposit.entry.currency ] }

      pairs = unlinked.flat_map do |withdrawal|
        deposits.fetch([ withdrawal.entry.amount, withdrawal.entry.currency ], []).filter_map do |deposit|
          days = (deposit.entry.date - withdrawal.entry.date).to_i
          [ [ days.abs, days.negative? ? 1 : 0, withdrawal.entry.date, deposit.id ], Move.new(withdrawal:, deposit:) ] if days.abs <= MATCH_DAYS
        end
      end

      used = Set.new
      pairs.sort_by(&:first).filter_map do |_, move|
        next if used.include?(move.withdrawal.id) || used.include?(move.deposit.id)

        used << move.withdrawal.id << move.deposit.id
        move
      end
    end

    def unlinked_deposits
      return [] if spending_account_ids.empty?

      nearby_transactions(spending_account_ids)
        .where(entries: { excluded: false })
        .where("entries.amount < 0")
        .where(kind: UNLINKED_KINDS)
        .where.missing(:transfer_as_inflow)
        .includes(:category, :entry)
        .to_a
    end

    def nearby_transactions(account_ids)
      window = (budget.start_date - MATCH_DAYS)..(budget.end_date + MATCH_DAYS)

      budget.family.transactions.visible.excluding_pending
        .merge(Entry.excluding_scheduled)
        .merge(Entry.excluding_split_parents)
        .where(entries: { account_id: account_ids, date: window })
    end

    def spending_account_ids
      @spending_account_ids ||= begin
        scope = budget.family.accounts.where(accountable_type: %w[Depository CreditCard]).where.not(id: account.id)
        scope = scope.where(id: budget.reporting_account_ids) if budget.reporting_account_ids

        scope.includes(:accountable)
          .reject { |a| a.depository? && SAVING_SUBTYPES.include?(a.subtype) }
          .map(&:id)
      end
    end

    # Spending from the fund that no move accounts for.
    def direct_spending
      moved = moves.map { |move| move.withdrawal.id }.to_set

      withdrawals.select do |withdrawal|
        next false if moved.include?(withdrawal.id) || !counted?(withdrawal)

        withdrawal.transfer_as_outflow.nil? || SPENDING_TRANSFER_KINDS.include?(withdrawal.kind)
      end
    end

    # Whether the period's budget totals include this transaction.
    def counted?(transaction)
      @counted_ids ||= begin
        ids = withdrawals.map(&:id) + moves.map { |move| move.deposit.id }
        budget.reportable_transactions.where(id: ids).ids.to_set
      end

      @counted_ids.include?(transaction.id)
    end

    def by_category(transactions)
      transactions.select { |transaction| counted?(transaction) }.each_with_object({}) do |transaction, totals|
        key = transaction.category&.parent_id || transaction.category_id || :uncategorized
        totals[key] = totals.fetch(key, 0.to_d) + converted(transaction.entry)
      end
    end

    def in_period?(transaction)
      transaction.entry.date.between?(budget.start_date, budget.end_date)
    end

    def converted(entry)
      Money.new(entry.amount.abs, entry.currency).exchange_to(budget.currency, date: entry.date).amount
    rescue Money::ConversionError
      0.to_d
    end
end
