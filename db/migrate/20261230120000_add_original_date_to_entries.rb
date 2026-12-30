class AddOriginalDateToEntries < ActiveRecord::Migration[8.1]
  # Databases that ran this under its first version number already have the column.
  def change
    add_column :entries, :original_date, :date, if_not_exists: true
  end
end
