class AddHttpEmailDeliveryToSiteSettings < ActiveRecord::Migration[8.1]
  def change
    change_table :site_settings, bulk: true do |t|
      t.string :email_delivery, default: "smtp", null: false
      t.string :email_api_provider, default: "resend", null: false
      t.text :email_api_key
    end
  end
end
