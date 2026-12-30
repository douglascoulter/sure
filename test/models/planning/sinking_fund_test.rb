require "test_helper"

class Planning::SinkingFundTest < ActiveSupport::TestCase
  test "adds the contribution from next month and pays purchases when they land" do
    rows = fund(purchases: [ purchase(700, "2026-03-01") ]).rows

    assert_equal [ 500, 600, 0 ], rows.first(3).map(&:balance)
    assert_equal 0, rows.first.added
    assert_equal 13 + 3, rows.size
  end

  test "reports the first month the fund runs short" do
    projection = fund(purchases: [ purchase(2000, "2026-03-01") ])

    assert_equal Date.new(2026, 3, 1), projection.first_shortfall.month
    assert_equal(-1300, projection.lowest.balance)
  end

  test "ignores purchases before this month and stops at five years" do
    projection = fund(purchases: [ purchase(100, "2025-12-01"), purchase(100, "2040-01-01") ])

    assert_equal 100, projection.total_planned
    assert_equal Planning::SinkingFund::MAX_MONTHS + 1, projection.rows.size
  end

  private
    def fund(purchases:)
      Planning::SinkingFund.new(balance: 500, contribution: 100, purchases:, as_of: Date.new(2026, 1, 15))
    end

    def purchase(amount, month)
      Planning::SinkingFund::Purchase.new(id: SecureRandom.uuid, name: "Trip", amount: amount.to_d, month: Date.parse(month))
    end
end
