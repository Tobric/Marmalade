# Register HTTPS email API delivery and apply SiteSetting email config after boot.
# Delivery still re-wraps per message in SmtpDeliveryGuard — this keeps Base in sync early.
# SmtpConfig.ensure_http_email_delivery_method! also registers on apply! (save path).

Rails.application.config.to_prepare do
  SmtpConfig.ensure_http_email_delivery_method!
end

Rails.application.config.after_initialize do
  SmtpConfig.ensure_http_email_delivery_method!

  connection = ActiveRecord::Base.connection
  next unless connection.table_exists?(:site_settings)
  next unless connection.column_exists?(:site_settings, :smtp_host)
  # Skip apply during mid-migrate boots before email_delivery exists.
  next unless connection.column_exists?(:site_settings, :email_delivery)

  SmtpConfig.apply!
rescue ActiveRecord::NoDatabaseError, ActiveRecord::StatementInvalid
  # Boot without DB (assets:precompile, first migrate).
end
