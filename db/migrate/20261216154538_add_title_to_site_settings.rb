class AddTitleToSiteSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :site_settings, :title, :string, default: "", null: false
  end
end
