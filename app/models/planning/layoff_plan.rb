# The layoff simulator for one user: what they saved, joined to their accounts,
# budget and spending.
class Planning::LayoffPlan
  KEY = "planning_layoff"
  BUCKETS = %w[needs discretionary fixed excluded].freeze
  SPENDING_SOURCES = %w[budget actual].freeze
  LEVERS = %w[use_emergency_fund use_severance use_unemployment use_investments].freeze
  AMOUNTS = %w[unemployment severance investments].freeze
  PRESETS = {
    "normal" => { "cut_discretionary" => 0, "cut_needs" => 0 },
    "trim" => { "cut_discretionary" => 50, "cut_needs" => 0 },
    "ramen" => { "cut_discretionary" => 100, "cut_needs" => 0 },
    "bunker" => { "cut_discretionary" => 100, "cut_needs" => 30 }
  }.freeze
  MAX_CUT_DISCRETIONARY = 100
  MAX_CUT_NEEDS = 50
  MAX_UNEMPLOYMENT_MONTHS = 120
  ACTUAL_MONTHS = 12

  Line = Data.define(:key, :name, :amount, :bucket)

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

  # Takes the form's fields. Fields that were not submitted keep their value.
  def update(attributes)
    attributes = attributes.to_h.stringify_keys

    preferences.update do |stored|
      LEVERS.each { |key| stored[key] = attributes[key] == "1" if attributes.key?(key) }
      AMOUNTS.each { |key| stored[key] = Planning::Preferences.amount(attributes[key]) if attributes.key?(key) }

      { "unemployment_months" => MAX_UNEMPLOYMENT_MONTHS,
        "cut_discretionary" => MAX_CUT_DISCRETIONARY,
        "cut_needs" => MAX_CUT_NEEDS }.each do |key, max|
        stored[key] = attributes[key].to_i.clamp(0, max) if attributes.key?(key)
      end

      stored.merge!(PRESETS.fetch(attributes["preset"])) if PRESETS.key?(attributes["preset"])

      stored["spending_source"] = attributes["spending_source"] if SPENDING_SOURCES.include?(attributes["spending_source"])

      if attributes.key?("account_ids")
        stored["account_ids"] = Array(attributes["account_ids"]).compact_blank & cash_accounts.map(&:id)
      end

      if attributes["buckets"].respond_to?(:to_h)
        chosen = attributes["buckets"].to_h.select { |_, bucket| BUCKETS.include?(bucket) }
        stored["buckets"] = (stored["buckets"] || {}).merge(chosen)
      end
    end
  end

  def lever?(key)
    settings.fetch(key, key != "use_investments")
  end

  def amount(key)
    settings[key].to_d
  end

  def unemployment_months
    settings.fetch("unemployment_months", 6)
  end

  def cut_discretionary
    settings.fetch("cut_discretionary", 100)
  end

  def cut_needs
    settings.fetch("cut_needs", 0)
  end

  def preset
    PRESETS.key(PRESETS.values.find { |cuts| cuts == { "cut_discretionary" => cut_discretionary, "cut_needs" => cut_needs } })
  end

  # The budget until it has category amounts, then what was actually spent.
  def spending_source
    settings["spending_source"] || (budget_amounts.any? ? "budget" : "actual")
  end

  def lines
    @lines ||= begin
      buckets = settings["buckets"] || {}
      amounts = spending_source == "budget" ? budget_amounts : actual_amounts

      amounts.map do |key, (name, amount, default_bucket)|
        Line.new(key:, name:, amount:, bucket: buckets.fetch(key, default_bucket))
      end.sort_by { |line| [ -line.amount, line.name ] }
    end
  end

  def bucket_total(bucket)
    lines.select { |line| line.bucket == bucket }.sum(0.to_d, &:amount)
  end

  def cash_accounts
    @cash_accounts ||= visible_accounts.where(accountable_type: "Depository").alphabetically.to_a
  end

  # Every cash account but health savings, until the user picks.
  def account_ids
    saved = settings["account_ids"]
    return saved & cash_accounts.map(&:id) if saved

    cash_accounts.reject { |account| account.subtype == "hsa" }.map(&:id)
  end

  def balances
    @balances ||= Planning::AccountBalances.new(cash_accounts, currency:, as_of:)
  end

  def emergency_fund
    balances.total(account_ids)
  end

  # A figure to start from when deciding what selling investments would raise.
  def taxable_investments
    accounts = visible_accounts.where(accountable_type: %w[Investment Crypto]).to_a.select(&:taxable?)
    Planning::AccountBalances.new(accounts, currency:, as_of:).total(accounts.map(&:id))
  end

  def runway
    @runway ||= Planning::Runway.new(
      needs: bucket_total("needs"),
      discretionary: bucket_total("discretionary"),
      fixed: bucket_total("fixed"),
      emergency_fund:,
      severance: amount("severance"),
      investments: amount("investments"),
      unemployment: amount("unemployment"),
      unemployment_months:,
      cut_discretionary: cut_discretionary / 100.to_d,
      cut_needs: cut_needs / 100.to_d,
      **LEVERS.index_with { |key| lever?(key) }.symbolize_keys
    )
  end

  # The cut levels a scenario "with cutbacks" applies: the chosen ones, or the
  # Ramen preset while nothing is being cut.
  def scenario_cuts
    return PRESETS.fetch("ramen") if cut_discretionary.zero? && cut_needs.zero?

    { "cut_discretionary" => cut_discretionary, "cut_needs" => cut_needs }
  end

  # Every mix of severance, investment sales and cutbacks, with unemployment
  # collected, shortest runway first.
  def scenarios
    cuts = scenario_cuts

    [ false, true ].product([ false, true ], [ false, true ]).map do |severance, investments, cut|
      scenario = runway.with(
        use_severance: severance,
        use_investments: investments,
        use_unemployment: true,
        cut_discretionary: cut ? cuts["cut_discretionary"] / 100.to_d : 0,
        cut_needs: cut ? cuts["cut_needs"] / 100.to_d : 0
      )
      { severance:, investments:, cut:, months: scenario.months }
    end.sort_by { |scenario| scenario[:months] }
  end

  private
    def preferences
      Planning::Preferences.new(user, KEY)
    end

    def visible_accounts
      user.finance_accounts.visible
    end

    # { key => [ name, monthly amount, default bucket ] } from the budget's
    # top-level categories, which include their subcategories.
    def budget_amounts
      @budget_amounts ||= budget.budget_categories.includes(:category).each_with_object({}) do |budget_category, amounts|
        category = budget_category.category
        next if category.nil? || category.parent_id.present?

        amount = budget_category.budgeted_spending.to_d
        next unless amount.positive?

        money = Money.new(amount, budget.currency)
        amounts[category.id] = [ category.display_name, money.exchange_to(currency, date: as_of).amount, "needs" ]
      rescue Money::ConversionError
        next
      end
    end

    # The monthly average over the last whole months, up to a year.
    def actual_amounts
      period = actual_period
      return {} unless period

      months = (period.end_date.year - period.start_date.year) * 12 + period.end_date.month - period.start_date.month + 1
      totals = IncomeStatement.new(user.family, user:).expense_totals(period:).category_totals

      totals.each_with_object({}) do |category_total, amounts|
        category = category_total.category
        next if category.parent_id.present? || !category_total.total.to_d.positive?

        key = category.id || (category.uncategorized? ? "uncategorized" : "other_investments")
        bucket = category.other_investments? ? "excluded" : "needs"
        amounts[key] = [ category.display_name, category_total.total.to_d / months, bucket ]
      end
    end

    def actual_period
      last_day = as_of.beginning_of_month - 1
      first_entry = user.family.entries.minimum(:date)
      return if first_entry.nil? || first_entry > last_day

      first_day = [ (as_of.beginning_of_month << ACTUAL_MONTHS), first_entry.beginning_of_month ].max
      Period.custom(start_date: first_day, end_date: last_day)
    end
end
