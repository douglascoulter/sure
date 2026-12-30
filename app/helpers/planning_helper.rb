module PlanningHelper
  def planning_money(amount, currency = Current.family.currency)
    Money.new(amount, currency).format(precision: 0)
  end

  def planning_month(date)
    l(date, format: "%b %Y")
  end

  # "7.4 months", or the word for money that does not run out.
  def planning_runway(months)
    return t("planning.layoffs.show.indefinite") if months.infinite?

    t("planning.layoffs.show.months", count: months.round(1), value: number_with_precision(months, precision: 1))
  end

  # What a lever adds to the runway, whether it is on or off.
  def planning_lever_effect(runway, lever)
    added = runway.months_added_by(lever)

    return t("planning.layoffs.show.effect.none") if added.nil?

    state = runway.public_send(lever) ? "on" : "off"
    return t("planning.layoffs.show.effect.#{state}_indefinite") if added.infinite?

    t("planning.layoffs.show.effect.#{state}", value: number_with_precision(added, precision: 1))
  end

  def planning_outlook(months)
    case
    when months.infinite? then [ :success, "covered" ]
    when months >= 12 then [ :success, "long" ]
    when months >= 8 then [ :info, "solid" ]
    when months >= 4 then [ :warning, "tight" ]
    when months.positive? then [ :destructive, "short" ]
    else [ :destructive, "none" ]
    end
  end
end
