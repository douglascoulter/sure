# How many months the money lasts after a layoff. Pure: every figure is handed
# in, in one currency, as monthly spending and lump sums.
#
# Unemployment offsets spending for its first months only. Benefit beyond the
# month's spending is not banked.
class Planning::Runway
  Month = Data.define(:number, :source, :on_unemployment)

  MAX_MONTHS = 600

  attr_reader :needs, :discretionary, :fixed, :emergency_fund, :severance, :investments,
              :unemployment, :unemployment_months, :cut_discretionary, :cut_needs,
              :use_emergency_fund, :use_severance, :use_unemployment, :use_investments

  # cut_discretionary and cut_needs are fractions of each bucket trimmed.
  def initialize(needs:, discretionary:, fixed:, emergency_fund:, severance:, investments:,
                 unemployment:, unemployment_months:, cut_discretionary: 0, cut_needs: 0,
                 use_emergency_fund: true, use_severance: true, use_unemployment: true, use_investments: false)
    @needs = needs.to_d
    @discretionary = discretionary.to_d
    @fixed = fixed.to_d
    @emergency_fund = emergency_fund.to_d
    @severance = severance.to_d
    @investments = investments.to_d
    @unemployment = unemployment.to_d
    @unemployment_months = unemployment_months.to_i
    @cut_discretionary = cut_discretionary.to_d
    @cut_needs = cut_needs.to_d
    @use_emergency_fund = use_emergency_fund
    @use_severance = use_severance
    @use_unemployment = use_unemployment
    @use_investments = use_investments
  end

  def with(**changes)
    self.class.new(**inputs.merge(changes))
  end

  # Monthly spending after cuts. Fixed costs are never cut.
  def monthly_spend
    fixed + needs * (1 - cut_needs) + discretionary * (1 - cut_discretionary)
  end

  def monthly_saving
    fixed + needs + discretionary - monthly_spend
  end

  def funds
    sources.sum { |_, amount| amount }
  end

  def drain(month_index)
    benefit = on_unemployment?(month_index) ? unemployment : 0
    [ monthly_spend - benefit, 0 ].max
  end

  # Months the funds last, fractional in the last one. Float::INFINITY when
  # they outlast MAX_MONTHS.
  def months
    @months ||= begin
      remaining = funds
      elapsed = 0
      result = Float::INFINITY

      while elapsed < MAX_MONTHS && monthly_spend.positive?
        cost = drain(elapsed)

        if cost.positive? && remaining <= cost
          result = elapsed + (remaining / cost).to_f
          break
        end

        remaining -= cost
        elapsed += 1
      end

      result
    end
  end

  def indefinite?
    months.infinite?.present?
  end

  # What the given lever adds, in months, whether it is on or off.
  def months_added_by(lever)
    enabled = public_send(lever)
    other = with(lever => !enabled).months
    on, off = enabled ? [ months, other ] : [ other, months ]

    return nil if on.infinite? && off.infinite?

    on - off
  end

  # Which source pays each month, in the order severance, investments,
  # emergency fund.
  def schedule(limit:)
    count = indefinite? ? limit : [ months.ceil, limit ].min
    left = sources.to_h

    (0...count).map do |index|
      cost = drain(index)
      source = nil

      if cost.positive?
        source = left.keys.find { |key| left[key].positive? }
        owed = cost
        left.each_key do |key|
          taken = [ left[key], owed ].min
          left[key] -= taken
          owed -= taken
        end
      end

      Month.new(number: index + 1, source: source, on_unemployment: on_unemployment?(index))
    end
  end

  # Funds left at the start of each month, never below zero.
  def balances(month_count)
    remaining = funds

    (0..month_count).map do |index|
      balance = [ remaining, 0 ].max
      remaining -= drain(index)
      balance
    end
  end

  private
    def on_unemployment?(month_index)
      use_unemployment && month_index < unemployment_months
    end

    def sources
      [
        [ :severance, use_severance ? severance : 0 ],
        [ :investments, use_investments ? investments : 0 ],
        [ :emergency_fund, use_emergency_fund ? emergency_fund : 0 ]
      ]
    end

    def inputs
      {
        needs:, discretionary:, fixed:, emergency_fund:, severance:, investments:,
        unemployment:, unemployment_months:, cut_discretionary:, cut_needs:,
        use_emergency_fund:, use_severance:, use_unemployment:, use_investments:
      }
    end
end
