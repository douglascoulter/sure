# A fund that takes a monthly contribution and pays for planned purchases in
# the months they land. Pure: amounts are in one currency.
class Planning::SinkingFund
  Purchase = Data.define(:id, :name, :amount, :month)
  Row = Data.define(:month, :added, :spent, :balance, :purchases)

  MIN_MONTHS = 12
  MONTHS_AFTER_LAST = 3
  MAX_MONTHS = 60

  attr_reader :balance, :contribution, :purchases, :start_month

  def initialize(balance:, contribution:, purchases:, as_of:)
    @balance = balance.to_d
    @contribution = contribution.to_d
    @purchases = purchases
    @start_month = as_of.beginning_of_month
  end

  def upcoming
    purchases.select { |purchase| purchase.month >= start_month }.sort_by(&:month)
  end

  def total_planned
    upcoming.sum(0.to_d, &:amount)
  end

  # This month first, with no contribution: the balance already reflects it.
  def rows
    @rows ||= begin
      running = balance
      by_month = upcoming.group_by(&:month)

      (0..horizon).map do |offset|
        month = start_month >> offset
        added = offset.zero? ? 0.to_d : contribution
        items = by_month.fetch(month, [])
        spent = items.sum(0.to_d, &:amount)
        running += added - spent

        Row.new(month:, added:, spent:, balance: running, purchases: items)
      end
    end
  end

  def lowest
    rows.min_by(&:balance)
  end

  def first_shortfall
    rows.find { |row| row.balance.negative? }
  end

  private
    def horizon
      last = upcoming.map { |purchase| offset_of(purchase.month) }.max.to_i
      [ MAX_MONTHS, [ last, MIN_MONTHS ].max + MONTHS_AFTER_LAST ].min
    end

    def offset_of(month)
      (month.year - start_month.year) * 12 + month.month - start_month.month
    end
end
