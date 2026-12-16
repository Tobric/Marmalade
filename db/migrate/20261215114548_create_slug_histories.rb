class CreateSlugHistories < ActiveRecord::Migration[8.1]
  def change
    create_table :slug_histories do |t|
      t.references :post, null: false, foreign_key: true
      t.string :slug, null: false

      t.timestamps
    end
    add_index :slug_histories, :slug, unique: true
  end
end
