# Skips outgoing mail until email delivery is configured in Site settings.
# Registered on ApplicationMailer so password resets and comment notices share the rule.
class SmtpDeliveryGuard
  def self.delivering_email(message)
    SmtpConfig.apply!
    settings = SiteSetting.current

    unless SmtpConfig.configured?(settings)
      message.perform_deliveries = false
      return
    end

    # Keep ActionMailer :test deliveries (assert_emails) — do not re-wrap to a
    # real transport in the test environment.
    return if Rails.env.test? && ActionMailer::Base.delivery_method == :test

    # mail() already called wrap_delivery_behavior! with ActionMailer's process
    # defaults. Updating ActionMailer::Base settings above is too late for this
    # message — always re-wrap to exactly one active path (never SMTP + API).
    if settings.http_api_delivery?
      ActionMailer::Base.wrap_delivery_behavior(
        message,
        :http_email,
        SmtpConfig.http_email_settings_hash(settings)
      )
    else
      ActionMailer::Base.wrap_delivery_behavior(
        message,
        :smtp,
        SmtpConfig.smtp_settings_hash(settings)
      )
    end
  end
end
