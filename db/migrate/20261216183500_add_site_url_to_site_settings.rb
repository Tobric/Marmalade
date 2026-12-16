class AddSiteUrlToSiteSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :site_settings, :site_url, :string, default: "", null: false
  end
end
