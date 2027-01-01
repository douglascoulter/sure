require "test_helper"

class AttentionListTest < ActiveSupport::TestCase
  setup do
    @user = users(:family_admin)
    @family = @user.family
    @family.recurring_transactions.destroy_all
  end

  test "lists bills that are late or due within a week" do
    bill = create_bill(name: "Rent", due_on: 3.days.from_now.to_date)
    late = create_bill(name: "Water", due_on: 20.days.ago.to_date)
    create_bill(name: "Insurance", due_on: 20.days.from_now.to_date)

    list = attention_list(include_bills: true)

    assert_equal [ late, bill ], list.bills.map(&:recurring_transaction)
    assert_equal 2, list.count
  end

  test "leaves bills out for a user without the bills pages" do
    create_bill(name: "Rent", due_on: Date.current)

    list = attention_list(include_bills: false)

    assert_empty list.bills
    assert list.empty?
  end

  private
    def attention_list(include_bills:)
      AttentionList.new(budget_status: BudgetStatus.new(nil), uncategorized_count: 0, user: @user, include_bills: include_bills)
    end

    def create_bill(name:, due_on:)
      series = @family.recurring_transactions.create!(
        account: accounts(:depository), name: name, amount: 100, currency: @family.currency,
        expected_day_of_month: due_on.day, last_occurrence_date: due_on.prev_month,
        next_expected_date: due_on, status: "active"
      )
      series.recurring_occurrences.destroy_all
      series.recurring_occurrences.create!(family: @family, original_due_on: due_on, due_on: due_on, currency: @family.currency)
      series
    end
end
