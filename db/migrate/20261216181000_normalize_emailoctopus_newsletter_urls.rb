class NormalizeEmailoctopusNewsletterUrls < ActiveRecord::Migration[8.1]
  EMAILOCTOPUS_HOST = "api.emailoctopus.com"
  CONTACTS_URL = "https://api.emailoctopus.com/lists/{{list_id}}/contacts"

  def up
    change_column_default :site_settings, :newsletter_http_method, from: "POST", to: "PUT"

    say_with_time "Normalize EmailOctopus host-only newsletter API URLs" do
      execute <<~SQL.squish
        UPDATE site_settings
        SET newsletter_api_url = '#{CONTACTS_URL}',
            newsletter_http_method = 'PUT',
            updated_at = CURRENT_TIMESTAMP
        WHERE newsletter_api_url IS NOT NULL
          AND (
            trim(newsletter_api_url) = 'https://#{EMAILOCTOPUS_HOST}'
            OR trim(newsletter_api_url) = 'https://#{EMAILOCTOPUS_HOST}/'
            OR trim(newsletter_api_url) = 'http://#{EMAILOCTOPUS_HOST}'
            OR trim(newsletter_api_url) = 'http://#{EMAILOCTOPUS_HOST}/'
          )
      SQL
    end
  end

  def down
    change_column_default :site_settings, :newsletter_http_method, from: "PUT", to: "POST"
  end
end
