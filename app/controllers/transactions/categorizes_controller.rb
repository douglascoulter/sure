class Transactions::CategorizesController < ApplicationController
  def show
    @breadcrumbs = [
      [ t("breadcrumbs.home"), root_path ],
      [ t("breadcrumbs.transactions"), transactions_path ],
      [ t("breadcrumbs.categorize"), nil ]
    ]
    @position = [ params[:position].to_i, 0 ].max
    groups = Transaction::Grouper.strategy.call(
      Current.annotatable_entries,
      limit: 1,
      offset: @position
    )

    @total_uncategorized = uncategorized_count
    start_run(@total_uncategorized) if params[:position].nil?

    if groups.empty?
      # Arriving with nothing to do goes back to the list; finishing a run, or
      # skipping past the last group, ends on a summary of it.
      redirect_to transactions_path, notice: t(".all_done") and return if params[:position].nil?

      @done = run_total(@total_uncategorized) - @total_uncategorized
      render :done and return
    end

    @group      = groups.first
    @categories = Current.family.categories.includes(:parent).alphabetically
    @run_total  = run_total(@total_uncategorized)
    @suggestions = Transaction::CategorySuggestions.new(Current.accessible_entries, @group, categories: @categories)
  end

  def create
    @position     = params[:position].to_i
    entry_ids     = Array.wrap(params[:entry_ids]).reject(&:blank?)
    all_entry_ids = Array.wrap(params[:all_entry_ids]).reject(&:blank?)
    remaining_ids = all_entry_ids - entry_ids

    category = Current.family.categories.find(params[:category_id])
    entries  = Current.annotatable_entries.excluding_split_parents.where(id: entry_ids)
    changed_ids = []
    count = entries.bulk_update!({ category_id: category.id }) { |entry| changed_ids << entry.entryable_id }
    Rule.apply_immediately_later(Current.family, changed_ids)

    if params[:create_rule] == "1" && (count.positive? || entry_ids.empty?)
      rule = Rule.create_from_grouping(
        Current.family,
        params[:grouping_key],
        category,
        transaction_type: params[:transaction_type]
      )
      if rule
        flash[:notice] = t(".rule_created", name: params[:grouping_key], category: category.name)
      else
        flash[:alert] = t(".rule_creation_failed")
      end
    end

    respond_to do |format|
      format.turbo_stream do
        remaining_entries = uncategorized_entries_for(remaining_ids)
        remaining_ids     = remaining_entries.map { |e| e.id.to_s }

        if remaining_ids.empty?
          render turbo_stream: turbo_stream.action(:redirect, transactions_categorize_path(position: @position))
        else
          @categories = Current.family.categories.includes(:parent).alphabetically
          streams = entry_ids.map { |id| turbo_stream.remove("categorize_entry_#{id}") }
          remaining_entries.each do |entry|
            streams << turbo_stream.replace(
              "categorize_entry_#{entry.id}",
              partial: "transactions/categorizes/entry_row",
              locals: { entry: entry, categories: @categories }
            )
          end
          streams << turbo_stream.replace("categorize_remaining",
            partial: "transactions/categorizes/remaining_count",
            locals: progress_locals)
          streams << turbo_stream.replace("categorize_group_summary",
            partial: "transactions/categorizes/group_summary",
            locals: { entries: remaining_entries })
          streams.concat(flash_notification_stream_items)
          render turbo_stream: streams
        end
      end
      format.html { redirect_to transactions_categorize_path(position: @position), notice: flash[:notice] || t(".categorized", count: count) }
    end
  end

  def preview_rule
    filter           = params[:filter].to_s.strip
    transaction_type = params[:transaction_type].presence
    entries          = filter.present? ? Entry.uncategorized_matching(Current.annotatable_entries, filter, transaction_type) : []
    @categories      = Current.family.categories.includes(:parent).alphabetically

    render turbo_stream: [
      turbo_stream.replace("categorize_group_title",
        partial: "transactions/categorizes/group_title",
        locals: { display_name: filter.presence || "…", color: "#737373", transaction_type: transaction_type }),
      turbo_stream.replace("categorize_group_summary",
        partial: "transactions/categorizes/group_summary",
        locals: { entries: entries }),
      turbo_stream.replace("categorize_transaction_list",
        partial: "transactions/categorizes/transaction_list",
        locals: { entries: entries, categories: @categories })
    ]
  end

  def assign_entry
    entry         = Current.annotatable_entries.excluding_split_parents.find(params[:entry_id])
    category      = Current.family.categories.find(params[:category_id])
    position      = params[:position].to_i
    all_entry_ids = Array.wrap(params[:all_entry_ids]).reject(&:blank?)
    remaining_ids = all_entry_ids - [ entry.id.to_s ]

    changed_ids = []
    Current.annotatable_entries.where(id: entry.id).bulk_update!({ category_id: category.id }) { |changed| changed_ids << changed.entryable_id }
    Rule.apply_immediately_later(Current.family, changed_ids)

    remaining_entries = uncategorized_entries_for(remaining_ids)
    remaining_ids     = remaining_entries.map { |e| e.id.to_s }

    streams = [ turbo_stream.remove("categorize_entry_#{entry.id}") ]
    if remaining_ids.empty?
      streams << turbo_stream.action(:redirect, transactions_categorize_path(position: position))
    else
      streams << turbo_stream.replace("categorize_remaining",
        partial: "transactions/categorizes/remaining_count",
        locals: progress_locals)
      streams << turbo_stream.replace("categorize_group_summary",
        partial: "transactions/categorizes/group_summary",
        locals: { entries: remaining_entries })
    end
    render turbo_stream: streams
  end

  private

    # A run starts on arriving from elsewhere in the app, which links here
    # without a position, and measures progress against the count at that point.
    def start_run(total)
      session[:categorize_run_total] = total
    end

    # Imports during a run can leave more to do than it started with.
    def run_total(remaining)
      [ session[:categorize_run_total].to_i, remaining ].max
    end

    def progress_locals
      remaining = uncategorized_count
      { total_uncategorized: remaining, run_total: run_total(remaining) }
    end

    def uncategorized_count
      Current.annotatable_entries.uncategorized_transactions.count
    end

    def uncategorized_entries_for(ids)
      return [] if ids.blank?
      Current.annotatable_entries
        .excluding_split_parents
        .where(id: ids)
        .uncategorized_transactions
        .to_a
    end
end
