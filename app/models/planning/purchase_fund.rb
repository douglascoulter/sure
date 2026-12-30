# The big purchases fund for one user. The balance and the monthly contribution
# come from an account and a budget category when chosen, else from what the
# user typed.
class Planning::PurchaseFund
  KEY = "planning_purchase_fund"
  SOURCES = %w[balance contribution].freeze
  MAX_PURCHASES = 100

  attr_reader :user, :budget, :as_of

  def initialize(user, budget:, as_of: Date.current)
    @user = user
    @budget = budget
    @as_of = as_of
  end

  def currency
    user.family.currency
  end

  def settings
    preferences.to_h
  end

  def update(attributes)
    attributes = attributes.to_h.stringify_keys

    preferences.update do |stored|
      SOURCES.each do |key|
        stored[key] = Planning::Preferences.amount(attributes[key]) if attributes.key?(key)
      end

      if attributes.key?("balance_account_id")
        stored["account_id"] = accounts.map(&:id).find { |id| id == attributes["balance_account_id"] }
      end

      if attributes.key?("contribution_category_id")
        stored["category_id"] = categories.map(&:id).find { |id| id == attributes["contribution_category_id"] }
      end
    end
  end

  def accounts
    @accounts ||= user.finance_accounts.visible.where(accountable_type: "Depository").alphabetically.to_a
  end

  def categories
    @categories ||= user.family.categories.roots.alphabetically.to_a
  end

  def account
    accounts.find { |account| account.id == settings["account_id"] }
  end

  def category
    categories.find { |category| category.id == settings["category_id"] }
  end

  def balance
    return settings["balance"].to_d unless account

    balances.total([ account.id ])
  end

  def unconverted_accounts
    account ? balances.unconverted : []
  end

  # The category's amount in the current budget.
  def contribution
    return settings["contribution"].to_d unless category

    amount = budget.budget_categories.find_by(category_id: category.id)&.budgeted_spending.to_d
    Money.new(amount, budget.currency).exchange_to(currency, date: as_of).amount
  rescue Money::ConversionError
    0.to_d
  end

  def purchases
    Array(settings["purchases"]).filter_map { |attributes| Planning::Purchase.load(attributes) }.sort_by(&:month)
  end

  def find_purchase(id)
    purchases.find { |purchase| purchase.id == id } || raise(ActiveRecord::RecordNotFound)
  end

  # Adds the purchase, or replaces the one with its id. False when invalid.
  def save_purchase(purchase)
    return false unless purchase.valid?

    preferences.update do |stored|
      others = Array(stored["purchases"]).reject { |attributes| attributes["id"] == purchase.id }

      if others.size >= MAX_PURCHASES
        purchase.errors.add(:base, :too_many, count: MAX_PURCHASES)
      else
        stored["purchases"] = others + [ purchase.stored ]
      end
    end

    purchase.errors.empty?
  end

  def delete_purchase(id)
    preferences.update do |stored|
      stored["purchases"] = Array(stored["purchases"]).reject { |attributes| attributes["id"] == id }
    end
  end

  def projection
    @projection ||= Planning::SinkingFund.new(
      balance:,
      contribution:,
      as_of:,
      purchases: purchases.map do |purchase|
        Planning::SinkingFund::Purchase.new(id: purchase.id, name: purchase.name, amount: purchase.amount.to_d, month: purchase.date)
      end
    )
  end

  private
    def preferences
      Planning::Preferences.new(user, KEY)
    end

    def balances
      @balances ||= Planning::AccountBalances.new(accounts, currency:, as_of:)
    end
end
