# Today's balances of a set of accounts in the family's currency.
class Planning::AccountBalances
  attr_reader :accounts, :currency

  def initialize(accounts, currency:, as_of: Date.current)
    @accounts = accounts.to_a
    @currency = currency
    @as_of = as_of
  end

  def amount_for(account)
    converted.fetch(account.id, 0.to_d)
  end

  def total(ids)
    ids.sum(0.to_d) { |id| converted.fetch(id, 0.to_d) }
  end

  # Accounts left out for want of an exchange rate.
  def unconverted
    accounts.reject { |account| converted.key?(account.id) }
  end

  private
    def converted
      @converted ||= accounts.each_with_object({}) do |account, balances|
        money = Money.new(account.balance.to_d, account.currency)
        balances[account.id] = money.exchange_to(currency, date: @as_of).amount
      rescue Money::ConversionError
        # Reported through #unconverted.
      end
    end
end
