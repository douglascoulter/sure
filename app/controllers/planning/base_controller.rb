class Planning::BaseController < ApplicationController
  include BudgetOwnership

  private
    def current_budget
      resolve_budget(Date.current)
    end

    def set_breadcrumbs(title)
      @breadcrumbs = [ [ t("breadcrumbs.home"), root_path ], [ title, nil ] ]
    end
end
