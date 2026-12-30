require "test_helper"

class Planning::PurchaseFundsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in @user = users(:family_admin)
    ensure_tailwind_build
  end

  test "projects a typed balance and contribution against planned purchases" do
    patch planning_purchase_fund_path, params: { fund: { balance: "500", contribution: "100", balance_account_id: "", contribution_category_id: "" } }
    post planning_purchase_fund_purchases_path, params: { purchase: { name: "Japan", amount: "5000", month: next_month } }

    assert_redirected_to planning_purchase_fund_path

    get planning_purchase_fund_path

    assert_response :ok
    assert_select "#purchase-fund-outlook [data-shortfall]"
    assert_select "#purchase-fund-months", text: /Japan/
  end

  test "reads the balance from the chosen account" do
    account = accounts(:depository)

    patch planning_purchase_fund_path, params: { fund: { balance_account_id: account.id } }
    get planning_purchase_fund_path

    assert_select "#fund_balance", count: 0
    assert_select "#purchase-fund-outlook", text: /#{Regexp.escape(Money.new(account.balance, account.currency).format(precision: 0))}/
  end

  test "edits and deletes a purchase" do
    post planning_purchase_fund_purchases_path, params: { purchase: { name: "Roof", amount: "9000", month: next_month } }
    id = purchases.sole["id"]

    get edit_planning_purchase_fund_purchase_path(id)
    assert_response :ok

    patch planning_purchase_fund_purchase_path(id), params: { purchase: { name: "New roof", amount: "9500", month: next_month } }
    assert_equal [ "New roof", "9500.0" ], purchases.sole.values_at("name", "amount")

    delete planning_purchase_fund_purchase_path(id)
    assert_empty purchases
  end

  test "refuses a purchase without a positive cost or a real month" do
    post planning_purchase_fund_purchases_path, params: { purchase: { name: "Boat", amount: "-1", month: "2026-13" } }

    assert_response :unprocessable_entity
    assert_nil @user.reload.preferences["planning_purchase_fund"]
  end

  private
    def next_month
      (Date.current >> 1).strftime("%Y-%m")
    end

    def purchases
      @user.reload.preferences.dig("planning_purchase_fund", "purchases")
    end
end
