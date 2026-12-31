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

  test "matches a withdrawal to a later deposit, even when the fund side is excluded" do
    before = reload_budget.overall_spending
    create_transaction(account: @checking, amount: 500, category: categories(:food_and_drink))
    create_transaction(account: @fund, amount: 300, excluded: true)
    create_transaction(account: @checking, amount: -300, category: categories(:food_and_drink))

    budget = reload_budget
    assert_equal 300, budget.sinking_fund_draw
    assert_equal 1300, budget.spending_limit
    assert_equal before + 500, budget.overall_spending
    assert_equal budget.actual_spending + 300, budget.overall_spending
  end

  test "keeps a deposit larger than its category's spending in the total" do
    before = reload_budget.overall_spending
    create_transaction(account: @checking, amount: 500)
    create_transaction(account: @fund, amount: 800, excluded: true)
    create_transaction(account: @checking, amount: -800, category: categories(:food_and_drink))

    budget = reload_budget
    assert_equal 800, budget.sinking_fund_draw
    assert_equal before + 500, budget.overall_spending
    assert_equal 1800 - budget.overall_spending, budget.left_to_spend
  end

  test "a matched withdrawal that budgets still count is not spending" do
    before = reload_budget.overall_spending
    create_transaction(account: @fund, amount: 300)
    create_transaction(account: @checking, amount: -300)

    budget = reload_budget
    assert_equal 300, budget.sinking_fund_draw
    assert_equal before, budget.overall_spending
  end

  test "pairs each deposit once, taking the one after the withdrawal" do
    date = Date.current.beginning_of_month + 10
    travel_to date + 5 do
      create_transaction(account: @fund, amount: 300, date: date, excluded: true)
      create_transaction(account: @checking, amount: -300, date: date - 1, name: "Before")
      create_transaction(account: @checking, amount: -300, date: date + 1, name: "After")

      draw = Budget::SinkingFundDraw.new(reload_budget)

      assert_equal 300, draw.amount
      assert_equal({ uncategorized: 300 }, draw.moved_in)
    end
  end

  test "counts money sent in the month it arrives" do
    start = Date.current.beginning_of_month
    create_transaction(account: @fund, amount: 300, date: start - 1, excluded: true)
    create_transaction(account: @checking, amount: -300, date: start)

    assert_equal 300, reload_budget.sinking_fund_draw
  end

  test "does not pair amounts that differ or are too far apart" do
    date = Date.current.beginning_of_month + 15
    travel_to date + 6 do
      create_transaction(account: @fund, amount: 300, date: date, excluded: true)
      create_transaction(account: @checking, amount: -301, date: date)
      create_transaction(account: @checking, amount: -300, date: date + 5)

      assert_equal 0, reload_budget.sinking_fund_draw
    end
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
