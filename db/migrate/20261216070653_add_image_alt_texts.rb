class AddImageAltTexts < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :featured_image_alt, :string, default: "", null: false
    add_column :posts, :social_image_alt, :string, default: "", null: false
    add_column :posts, :images_alts, :text, default: "{}", null: false
    add_column :site_settings, :profile_image_alt, :string, default: "", null: false
  end
end
