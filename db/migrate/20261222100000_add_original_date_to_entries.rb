class AddOriginalDateToEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :entries, :original_date, :date
  end
end
