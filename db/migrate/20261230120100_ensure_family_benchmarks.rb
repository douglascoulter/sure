# AddOriginalDateToEntries first shipped in this fork as 20261222100000, the
# version CreateFamilyBenchmarks has upstream. A database that ran the former
# records that version as applied and skips the latter.
class EnsureFamilyBenchmarks < ActiveRecord::Migration[8.1]
  def up
    create_table :family_benchmarks, id: :uuid, if_not_exists: true do |t|
      t.references :family, null: false, foreign_key: true, type: :uuid, index: false
      t.references :security, null: false, foreign_key: true, type: :uuid
      t.boolean :primary, null: false, default: false

      t.timestamps
    end

    add_index :family_benchmarks, %i[family_id security_id], unique: true, if_not_exists: true
    add_index :family_benchmarks, :family_id, unique: true, where: '"primary"',
      name: "index_family_benchmarks_on_family_id_where_primary", if_not_exists: true
  end

  # The table belongs to CreateFamilyBenchmarks, so rolling this back keeps it.
  def down
  end
end
