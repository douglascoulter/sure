# A thin bar showing how far along something is, or one figure's size against
# the largest in a list. For shares of a whole use DS::ProportionBar.
#
# The bar is hidden from screen readers unless it has a label, so leave the
# label off only when the figure is written beside it.
class DS::ProgressBar < DesignSystemComponent
  TONES = { success: "bg-success", destructive: "bg-destructive" }.freeze

  attr_reader :percent, :label, :opts

  def initialize(percent:, tone: :success, label: nil, **opts)
    @percent = percent.to_f.clamp(0, 100).round
    @tone = TONES.key?(tone.to_sym) ? tone.to_sym : :success
    @label = label
    @opts = opts
  end

  def track_options
    accessibility = if label
      { role: "progressbar", aria: { label: label, valuenow: percent, valuemin: 0, valuemax: 100 } }
    else
      { aria: { hidden: true } }
    end

    opts.except(:class).merge(accessibility, class: class_names("h-1.5 rounded-full bg-container-inset overflow-hidden", opts[:class]))
  end

  def fill_classes
    class_names("h-full rounded-full motion-safe:transition-all", TONES.fetch(@tone))
  end
end
