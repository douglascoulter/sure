require "test_helper"

class Planning::LayoffsControllerTest < ActionDispatch::IntegrationTest
  include EntriesTestHelper

  setup do
    sign_in @user = users(:family_admin)
    ensure_tailwind_build
  end

  test "shows the simulator from actual spending when nothing is budgeted" do
    create_transaction(account: accounts(:depository), amount: 1200, category: categories(:food_and_drink),
                       date: Date.current.beginning_of_month - 10)

    get planning_layoff_path

    assert_response :ok
    assert_select "#layoff-runway"
    assert_select "#layoff-drawdown-chart"
    assert_select "#layoff-scenarios tbody tr", count: 8
    assert_select "#layoff_bucket_#{categories(:food_and_drink).id}"
  end

  test "saves levers, figures, presets, accounts and category buckets" do
    category = categories(:food_and_drink)

    patch planning_layoff_path, params: { layoff: {
      use_severance: "0", severance: "15000", unemployment_months: "999", cut_needs: "0", preset: "bunker",
      account_ids: [ "", accounts(:depository).id, accounts(:investment).id ],
      buckets: { category.id => "discretionary", "uncategorized" => "nonsense" }
    } }

    assert_redirected_to planning_layoff_path
    settings = @user.reload.preferences.fetch("planning_layoff")
    assert_equal false, settings["use_severance"]
    assert_equal "15000.0", settings["severance"]
    assert_equal 120, settings["unemployment_months"]
    assert_equal 30, settings["cut_needs"]
    assert_equal [ accounts(:depository).id ], settings["account_ids"]
    assert_equal({ category.id => "discretionary" }, settings["buckets"])
  end

  test "another family's account cannot be drawn on" do
    other = users(:empty).family.accounts.create!(name: "Theirs", balance: 500, currency: "USD", accountable: Depository.new)

    patch planning_layoff_path, params: { layoff: { account_ids: [ other.id ] } }

    assert_empty @user.reload.preferences.dig("planning_layoff", "account_ids")
  end
end
