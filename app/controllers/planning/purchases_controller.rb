class Planning::PurchasesController < Planning::BaseController
  before_action :set_fund

  def new
    @purchase = Planning::Purchase.new(month: (Date.current >> 3).strftime("%Y-%m"))
  end

  def create
    @purchase = Planning::Purchase.new(purchase_params)
    save(:new)
  end

  def edit
    @purchase = @fund.find_purchase(params[:id])
  end

  def update
    @purchase = @fund.find_purchase(params[:id])
    @purchase.assign_attributes(purchase_params)
    save(:edit)
  end

  def destroy
    @fund.delete_purchase(params[:id])
    redirect_to planning_purchase_fund_path, notice: t(".success"), status: :see_other
  end

  private
    def set_fund
      @fund = Planning::PurchaseFund.new(Current.user, budget: current_budget)
    end

    def purchase_params
      params.require(:purchase).permit(:name, :amount, :month)
    end

    def save(template)
      return render template, status: :unprocessable_entity unless @fund.save_purchase(@purchase)

      respond_to do |format|
        format.html { redirect_to planning_purchase_fund_path, notice: t(".success") }
        format.turbo_stream do
          flash[:notice] = t(".success")
          render turbo_stream: turbo_stream.action(:redirect, planning_purchase_fund_path)
        end
      end
    end
end
