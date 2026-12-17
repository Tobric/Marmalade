# Skips outgoing mail until SMTP is configured in Site settings.
# Registered on ApplicationMailer so password resets and comment notices share the rule.
class SmtpDeliveryGuard
  def self.delivering_email(message)
    SmtpConfig.apply!

    unless SmtpConfig.configured?
      message.perform_deliveries = false
      return
    end

    # mail() already called wrap_delivery_behavior! with ActionMailer's process
    # defaults (localhost:25). Updating ActionMailer::Base.smtp_settings above is
    # too late for this message — re-wrap so delivery uses SiteSetting SMTP.
    return unless message.delivery_method.is_a?(Mail::SMTP)

    ActionMailer::Base.wrap_delivery_behavior(
      message,
      :smtp,
      SmtpConfig.smtp_settings_hash
    )
  end
end
