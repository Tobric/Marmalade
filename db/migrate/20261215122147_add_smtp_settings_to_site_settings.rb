class AddSmtpSettingsToSiteSettings < ActiveRecord::Migration[8.1]
  def change
    change_table :site_settings, bulk: true do |t|
      t.string :smtp_host
      t.integer :smtp_port, default: 587, null: false
      t.text :smtp_username
      t.text :smtp_password
      t.string :smtp_from_address
    end
  end
end
