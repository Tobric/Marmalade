# Single admin user for the Beta (one role only). Override via env for non-dev installs.
email = ENV.fetch("MARMALADE_ADMIN_EMAIL", "admin@example.com")
password = ENV.fetch("MARMALADE_ADMIN_PASSWORD", "change-me-now")

User.find_or_create_by!(email_address: email) do |user|
  user.password = password
end

Theme.ensure_bundled!
settings = SiteSetting.current
settings.update!(
  name: ENV.fetch("MARMALADE_SITE_NAME", "Marmalade"),
  description: ENV.fetch("MARMALADE_SITE_TAGLINE", "A quiet place for posts."),
  active_theme_key: Theme::BUNDLED_KEY
)

puts "Admin ready: #{email}"
puts "Theme: #{settings.active_theme_key}"
