# The few categories most likely to suit a group of uncategorized transactions:
# those used before for the same merchant or name, or else the ones used most
# for money moving in the same direction.
class Transaction::CategorySuggestions
  LIMIT = 3
  RECENT = 6.months

  # +entries+ is pre-scoped to what the caller may see.
  def initialize(entries, group, categories:)
    @entries = entries
    @group = group
    @categories = categories.index_by(&:id)
  end

  def categories
    @categories.values_at(*(from_history? ? history_ids : common_ids)).compact
  end

  def from_history?
    history_ids.any?
  end

  private
    attr_reader :entries, :group

    def history_ids
      @history_ids ||= begin
        matching = if group.merchant
          categorized.where(transactions: { merchant_id: group.merchant.id })
        else
          categorized.where("LOWER(entries.name) = LOWER(?)", group.grouping_key)
        end

        top_ids(matching)
      end
    end

    def common_ids
      @common_ids ||= top_ids(categorized.where(entries: { date: RECENT.ago.to_date.. }))
    end

    def categorized
      direction = group.transaction_type == "income" ? "entries.amount < 0" : "entries.amount >= 0"

      entries
        .joins("INNER JOIN transactions ON transactions.id = entries.entryable_id AND entries.entryable_type = 'Transaction'")
        .where.not(transactions: { category_id: nil })
        .where.not(transactions: { kind: Transaction::UNCATEGORIZED_EXCLUDED_KINDS })
        .where(entries: { excluded: false })
        .where(direction)
    end

    def top_ids(scope)
      scope
        .group("transactions.category_id")
        .order(Arel.sql("COUNT(*) DESC, MAX(entries.date) DESC"))
        .limit(LIMIT)
        .count
        .keys
    end
end
