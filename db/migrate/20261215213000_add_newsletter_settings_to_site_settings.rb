class AddNewsletterSettingsToSiteSettings < ActiveRecord::Migration[8.1]
  def change
    change_table :site_settings, bulk: true do |t|
      t.string :newsletter_api_url
      t.text :newsletter_api_key
      t.string :newsletter_list_id
      t.string :newsletter_http_method, default: "POST", null: false
      t.string :newsletter_auth_header, default: "Authorization", null: false
      t.string :newsletter_auth_value_template, default: "Bearer {{api_key}}", null: false
      t.text :newsletter_json_body, default: "{\"email_address\":\"{{email}}\",\"status\":\"subscribed\"}", null: false
      t.string :newsletter_success_message, default: "Thanks. You are subscribed.", null: false
      t.string :newsletter_error_message, default: "Sorry, the signup could not be completed. Please try again.", null: false
    end
  end
end
