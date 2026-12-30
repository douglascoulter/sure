# Something to be paid for out of the big purchases fund in a given month.
class Planning::Purchase
  include ActiveModel::Model

  MONTH_FORMAT = /\A\d{4}-(0[1-9]|1[0-2])\z/

  attr_accessor :id, :name, :amount, :month

  validates :name, presence: true, length: { maximum: 100 }
  validates :amount, numericality: { greater_than: 0, less_than: 1_000_000_000_000 }
  validates :month, format: { with: MONTH_FORMAT }

  # Nil for a stored entry that no longer reads as a purchase.
  def self.load(attributes)
    purchase = new(attributes.slice("id", "name", "amount", "month"))
    purchase if purchase.valid?
  end

  def initialize(attributes = {})
    super
    self.id ||= SecureRandom.uuid
  end

  def persisted?
    false
  end

  def date
    Date.strptime(month, "%Y-%m")
  end

  def stored
    { "id" => id, "name" => name.strip, "amount" => BigDecimal(amount.to_s).to_s("F"), "month" => month }
  end
end
