# Apply configured public site URL to route/mailer defaults after boot.
# Controllers also override via ApplicationController#default_url_options.
Rails.application.config.after_initialize do
  SiteSetting.capture_mailer_url_fallback!

  next unless ActiveRecord::Base.connection.data_source_exists?("site_settings")
  next unless ActiveRecord::Base.connection.column_exists?(:site_settings, :site_url)

  SiteSetting.apply_public_url_options!
rescue ActiveRecord::NoDatabaseError, ActiveRecord::StatementInvalid, ActiveRecord::DatabaseConnectionError
  # DB or column may not exist yet during setup / migrate.
end
