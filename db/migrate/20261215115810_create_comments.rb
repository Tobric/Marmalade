class CreateComments < ActiveRecord::Migration[8.1]
  def change
    create_table :comments do |t|
      t.references :post, null: false, foreign_key: true
      t.string :author_name, null: false
      t.string :author_email
      t.text :body, null: false
      t.string :status, null: false, default: "pending"
      t.string :ip_address
      t.string :user_agent

      t.timestamps
    end

    add_index :comments, :status
    add_index :comments, [ :post_id, :status ]
    add_index :comments, [ :ip_address, :created_at ]
  end
end
