# Ensure the bundled default theme row exists once at boot (not on every Liquid render).
Rails.application.config.after_initialize do
  next unless ActiveRecord::Base.connection.data_source_exists?("themes")

  Theme.ensure_bundled!
rescue ActiveRecord::NoDatabaseError, ActiveRecord::StatementInvalid, ActiveRecord::DatabaseConnectionError
  # DB may not exist yet during setup / migrate.
end
