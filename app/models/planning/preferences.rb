# One planner's saved settings, kept in the user's preferences so the fork adds
# no tables of its own to the schema.
class Planning::Preferences
  def initialize(user, key)
    @user = user
    @key = key
  end

  def to_h
    stored = @user.preferences&.dig(@key)
    stored.is_a?(Hash) ? stored : {}
  end

  # Yields a copy of the settings under a row lock, then saves it.
  def update
    @user.transaction do
      @user.lock!
      preferences = (@user.preferences || {}).deep_dup
      settings = preferences[@key].is_a?(Hash) ? preferences[@key] : {}
      yield settings
      @user.update!(preferences: preferences.merge(@key => settings))
    end
  end

  # A typed figure as a stored string: blank is nil, and anything that is not a
  # non-negative number is nil too.
  def self.amount(value)
    number = BigDecimal(value.to_s.strip, exception: false)
    number.to_s("F") if number&.finite? && !number.negative?
  end
end
