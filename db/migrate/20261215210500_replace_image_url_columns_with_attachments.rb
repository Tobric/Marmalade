class ReplaceImageUrlColumnsWithAttachments < ActiveRecord::Migration[8.1]
  def change
    remove_column :site_settings, :profile_image_url, :string
    remove_column :posts, :og_image, :string
  end
end
