# A bar showing how far along something is, or one figure's size against
# the largest in a list. For shares of a whole use DS::ProportionBar.
#
# The bar is hidden from screen readers unless it has a label, so leave the
# label off only when the figure is written beside it.
class DS::ProgressBar < DesignSystemComponent
  TONES = { success: "bg-success", warning: "bg-warning", destructive: "bg-destructive" }.freeze
  SIZES = { sm: "h-1.5", md: "h-2.5" }.freeze

  attr_reader :percent, :label, :marker, :marker_title, :opts

  # @param percent [Numeric] how full the bar is, clamped to 0..100
  # @param tone [Symbol] :success (default), :warning or :destructive
  # @param size [Symbol] :sm (default) or :md
  # @param marker [Numeric, nil] where to draw a tick across the bar, such as
  #   how far along spending would be by today
  # @param marker_title [String, nil] what the tick stands for
  def initialize(percent:, tone: :success, size: :sm, label: nil, marker: nil, marker_title: nil, **opts)
    @percent = percent.to_f.clamp(0, 100).round
    @tone = TONES.key?(tone.to_sym) ? tone.to_sym : :success
    @size = SIZES.key?(size.to_sym) ? size.to_sym : :sm
    @label = label
    @marker = marker&.to_f&.clamp(0, 100)
    @marker_title = marker_title
    @opts = opts
  end

  def track_options
    accessibility = if label
      { role: "progressbar", aria: { label: label, valuenow: percent, valuemin: 0, valuemax: 100 } }
    else
      { aria: { hidden: true } }
    end

    opts.except(:class).merge(accessibility, class: class_names(SIZES.fetch(@size), "rounded-full bg-surface-inset overflow-hidden", opts[:class]))
  end

  def fill_classes
    class_names("h-full rounded-full motion-safe:transition-all", TONES.fetch(@tone))
  end
end
