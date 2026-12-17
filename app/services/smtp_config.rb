# Applies admin Site SMTP settings to Action Mailer when configured.
# Delivery is skipped until host + from address are set (inbox-only until then).
class SmtpConfig
  DEFAULT_PORT = 587

  def self.configured?(settings = SiteSetting.current)
    settings.smtp_configured?
  end

  def self.apply!(settings = SiteSetting.current)
    return unless configured?(settings)

    ActionMailer::Base.default from: settings.smtp_from_address

    # Keep :test in the test environment unless a test switched to :smtp.
    return if Rails.env.test? && ActionMailer::Base.delivery_method == :test

    ActionMailer::Base.delivery_method = :smtp
    ActionMailer::Base.smtp_settings = smtp_settings_hash(settings)
  end

  def self.smtp_settings_hash(settings = SiteSetting.current)
    {
      address: settings.smtp_host.to_s.strip.presence,
      port: settings.smtp_port.presence || DEFAULT_PORT,
      user_name: settings.smtp_username.to_s.strip.presence,
      password: settings.smtp_password.presence,
      authentication: :plain,
      enable_starttls_auto: true
    }.compact
  end
end

