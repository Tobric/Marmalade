class CreateSiteSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :site_settings do |t|
      t.string :name, null: false, default: "Marmalade"
      t.text :description, default: "", null: false
      t.string :profile_image_url
      t.text :sidebar_html, default: "", null: false
      t.text :menu_json, default: "[]", null: false
      t.integer :excerpt_word_limit, default: 150, null: false
      t.boolean :about_cue_enabled, default: false, null: false
      t.string :about_cue_text, default: "About", null: false
      t.boolean :share_facebook, default: true, null: false
      t.boolean :share_x, default: true, null: false
      t.boolean :share_linkedin, default: true, null: false
      t.text :header_scripts, default: "", null: false
      t.string :active_theme_key, default: "default", null: false
      t.boolean :comments_enabled, default: false, null: false

      t.timestamps
    end
  end
end
