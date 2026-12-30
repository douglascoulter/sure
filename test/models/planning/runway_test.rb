require "test_helper"

class Planning::RunwayTest < ActiveSupport::TestCase
  test "funds are spent at the monthly rate, fractional in the last month" do
    assert_in_delta 2.5, runway(emergency_fund: 5000, use_unemployment: false).months
  end

  test "unemployment offsets spending only for as long as it lasts" do
    # Two months drawing 1,000 each, then 2,000 a month.
    assert_in_delta 3.5, runway(emergency_fund: 5000, unemployment: 1000, unemployment_months: 2).months
  end

  test "benefit covering all spending does not make the money last forever" do
    plan = runway(emergency_fund: 4000, unemployment: 2500, unemployment_months: 3)

    assert_not plan.indefinite?
    assert_in_delta 5.0, plan.months
  end

  test "money lasts indefinitely with nothing to spend" do
    assert runway(needs: 0, emergency_fund: 100).indefinite?
  end

  test "fixed costs are never cut" do
    plan = runway(needs: 1000, discretionary: 500, fixed: 1500, cut_needs: 0.5, cut_discretionary: 1)

    assert_equal 2000, plan.monthly_spend
    assert_equal 1000, plan.monthly_saving
  end

  test "a lever reports what it adds whether on or off" do
    plan = runway(emergency_fund: 4000, severance: 2000, use_severance: false, use_unemployment: false)

    assert_in_delta 1.0, plan.months_added_by(:use_severance)
    assert_in_delta 2.0, plan.months_added_by(:use_emergency_fund)
  end

  test "severance is spent first, then investments, then the emergency fund" do
    plan = runway(severance: 2000, investments: 2000, emergency_fund: 2000, use_investments: true, use_unemployment: false)

    assert_equal %i[severance investments emergency_fund], plan.schedule(limit: 24).map(&:source)
  end

  test "balances never drop below zero" do
    assert_equal [ 3000, 1000, 0, 0 ], runway(emergency_fund: 3000, use_unemployment: false).balances(3)
  end

  private
    def runway(**overrides)
      Planning::Runway.new(**{
        needs: 2000, discretionary: 0, fixed: 0, emergency_fund: 0, severance: 0, investments: 0,
        unemployment: 0, unemployment_months: 0
      }.merge(overrides))
    end
end
