# Apply SiteSetting SMTP to Action Mailer after boot (production default is localhost:25).
# Delivery still re-wraps per message in SmtpDeliveryGuard — this keeps Base in sync early.
Rails.application.config.after_initialize do
  next if Rails.env.test?
  next unless ActiveRecord::Base.connection.data_source_exists?("site_settings")
  next unless ActiveRecord::Base.connection.column_exists?(:site_settings, :smtp_host)

  SmtpConfig.apply!
rescue ActiveRecord::NoDatabaseError, ActiveRecord::StatementInvalid, ActiveRecord::DatabaseConnectionError
  # DB or column may not exist yet during setup / migrate.
end
