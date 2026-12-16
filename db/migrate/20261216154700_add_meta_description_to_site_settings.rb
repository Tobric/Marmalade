class AddMetaDescriptionToSiteSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :site_settings, :meta_description, :text, default: "", null: false
  end
end
