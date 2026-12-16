class CreateThemes < ActiveRecord::Migration[8.1]
  def change
    create_table :themes do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.string :source, null: false, default: "uploaded"
      t.string :root_path
      t.integer :api_version, null: false, default: 1
      t.text :validation_error
      t.boolean :broken, default: false, null: false

      t.timestamps
    end
    add_index :themes, :key, unique: true
  end
end
