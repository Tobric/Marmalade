# Applies admin Site email settings to Action Mailer (SMTP relay or HTTPS API).
# Delivery is skipped until the active method is fully configured.
class SmtpConfig
  DEFAULT_PORT = 587
  DELIVERY_SMTP = "smtp"
  DELIVERY_HTTP_API = "http_api"
  DELIVERIES = [ DELIVERY_SMTP, DELIVERY_HTTP_API ].freeze

  # Mail gem defaults are 5s; short enough that firewalled SMTP ports look like
  # flaky timeouts. Slightly longer keeps real slow relays workable and still fails
  # fast when the port is blocked.
  OPEN_TIMEOUT = 15
  READ_TIMEOUT = 15

  def self.configured?(settings = SiteSetting.current)
    settings.email_configured?
  end

  def self.apply!(settings = SiteSetting.current)
    return unless configured?(settings)

    ActionMailer::Base.default from: settings.smtp_from_address

    # Keep :test in the test environment unless a test switched away from :test.
    return if Rails.env.test? && ActionMailer::Base.delivery_method == :test

    ensure_http_email_delivery_method!

    if settings.http_api_delivery?
      ActionMailer::Base.delivery_method = :http_email
      ActionMailer::Base.http_email_settings = http_email_settings_hash(settings)
    else
      ActionMailer::Base.delivery_method = :smtp
      ActionMailer::Base.smtp_settings = smtp_settings_hash(settings)
    end
  end

  # add_delivery_method defines http_email_settings= — must run before apply!
  # (boot initializer can be skipped on reload / mid-migrate; after_commit still applies).
  def self.ensure_http_email_delivery_method!
    return if ActionMailer::Base.respond_to?(:http_email_settings=)

    ActionMailer::Base.add_delivery_method :http_email, HttpEmailDeliveryMethod
  end



  def self.smtp_settings_hash(settings = SiteSetting.current)
    {
      address: settings.smtp_host.to_s.strip.presence,
      port: settings.smtp_port.presence || DEFAULT_PORT,
      domain: helo_domain(settings),
      user_name: settings.smtp_username.to_s.strip.presence,
      password: settings.smtp_password.presence,
      authentication: :plain,
      enable_starttls_auto: true,
      open_timeout: OPEN_TIMEOUT,
      read_timeout: READ_TIMEOUT
    }.compact
  end

  def self.http_email_settings_hash(settings = SiteSetting.current)
    {
      provider: settings.email_api_provider.to_s,
      api_key: settings.email_api_key.presence,
      from: settings.smtp_from_address.to_s.strip.presence,
      sender_name: settings.name.to_s.strip.presence,
      domain: helo_domain(settings)
    }.compact
  end

  # EHLO/HELO identity — prefer public site host, else domain of From.
  def self.helo_domain(settings = SiteSetting.current)
    host = settings.public_url_options&.dig(:host).presence
    return host if host.present?

    from = settings.smtp_from_address.to_s.strip
    from.split("@", 2).last.presence
  end

  # Admin flash / logs: turn bare "execution expired" into actionable text.
  def self.humanize_delivery_error(error, settings = SiteSetting.current)
    base = error.message.to_s.strip.presence || error.class.name

    if settings.http_api_delivery?
      provider = settings.email_api_provider.to_s.presence || "http_api"
      return "#{base} (#{provider} HTTPS API). Check the API key and that the From address is verified with the provider."
    end

    host = settings.smtp_host.to_s.strip.presence || "(unset host)"
    port = settings.smtp_port.presence || DEFAULT_PORT

    if timeout_error?(error)
      "#{base} connecting to #{host}:#{port}. " \
        "Outbound SMTP may be blocked in this environment — switch Email delivery to an HTTPS API " \
        "(Resend, Brevo, SendGrid, Mailgun), or use a host that allows SMTP on ports 25/465/587."
    else
      "#{base} (#{host}:#{port})"
    end
  end

  def self.timeout_error?(error)
    error.is_a?(Net::OpenTimeout) ||
      error.is_a?(Net::ReadTimeout) ||
      error.is_a?(Timeout::Error) ||
      error.message.to_s.match?(/execution expired|timed? out/i)
  end
  private_class_method :timeout_error?
end
