namespace :planning do
  resource :layoff, only: %i[show update]
  resource :purchase_fund, only: %i[show update] do
    resources :purchases, only: %i[new create edit update destroy]
  end
end
