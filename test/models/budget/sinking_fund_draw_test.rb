require "test_helper"

class Budget::SinkingFundDrawTest < ActiveSupport::TestCase
  include EntriesTestHelper

  setup do
    @user = users(:family_admin)
    @family = @user.family
    @checking = accounts(:depository)
    @fund = @family.accounts.create!(
      owner: @user, name: "Sinking fund", currency: "USD", balance: 5000,
      accountable: Depository.new(subtype: "savings")
    )
    choose_fund(@fund.id)
    @budget = Budget.find_or_bootstrap(@family, start_date: Date.current, user: @user)
    @budget.update!(budgeted_spending: 1000)
  end

  test "adds transfers into checking and cards to the limit" do
    create_transfer(from_account: @fund, to_account: @checking, amount: 300)
    create_transfer(from_account: @fund, to_account: accounts(:credit_card), amount: 200)

    budget = reload_budget
    assert_equal 500, budget.sinking_fund_draw
    assert_equal 1500, budget.spending_limit
    assert_equal 1500 - budget.actual_spending, budget.left_to_spend
  end

  test "counts spending paid straight from the fund" do
    spent = reload_budget.actual_spending
    create_transaction(account: @fund, amount: 250)

    budget = reload_budget
    assert_equal 250, budget.sinking_fund_draw
    assert_equal spent + 250, budget.actual_spending
  end

  test "ignores money going into the fund and moves to other savings" do
    savings = @family.accounts.create!(
      owner: @user, name: "Emergency", currency: "USD", balance: 0,
      accountable: Depository.new(subtype: "savings")
    )
    create_transfer(from_account: @checking, to_account: @fund, amount: 400)
    create_transfer(from_account: @fund, to_account: savings, amount: 100)

    assert_equal 0, reload_budget.sinking_fund_draw
  end

  test "ignores other months" do
    create_transfer(from_account: @fund, to_account: @checking, amount: 300, date: Date.current.beginning_of_month - 1.day)

    assert_equal 0, reload_budget.sinking_fund_draw
  end

  test "is zero until a fund account is chosen" do
    choose_fund("")
    create_transfer(from_account: @fund, to_account: @checking, amount: 300)

    budget = reload_budget
    assert_nil budget.sinking_fund_account
    assert_equal 1000, budget.spending_limit
  end

  private
    def choose_fund(account_id)
      Planning::PurchaseFund.new(@user, budget: nil).update(balance_account_id: account_id)
    end

    def reload_budget
      Budget.find(@budget.id).tap { |budget| budget.current_user = @user.reload }
    end
end
