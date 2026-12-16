class AddSitemapEnabledToSiteSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :site_settings, :sitemap_enabled, :boolean, null: false, default: true
  end
end
