class AddSeoSchemaAndAuthorToSiteSettings < ActiveRecord::Migration[8.0]
  def change
    add_column :site_settings, :schema_entity_type, :string, default: "Person", null: false
    add_column :site_settings, :author_name, :string, default: "", null: false
    add_column :site_settings, :author_url, :string, default: "", null: false
    add_column :site_settings, :author_same_as, :text, default: "", null: false
  end
end
