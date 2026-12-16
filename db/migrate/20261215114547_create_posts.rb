class CreatePosts < ActiveRecord::Migration[8.1]
  def change
    create_table :posts do |t|
      t.string :title, null: false
      t.string :slug, null: false
      t.text :body_markdown, null: false, default: ""
      t.text :body_html, null: false, default: ""
      t.string :status, null: false, default: "draft"
      t.datetime :published_at
      t.string :seo_title
      t.text :seo_description
      t.string :og_image
      t.string :canonical_url
      t.boolean :exclude_from_sitemap, null: false, default: false

      t.timestamps
    end
    add_index :posts, :slug, unique: true
    add_index :posts, :status
    add_index :posts, :published_at
  end
end
