# Skips outgoing mail until SMTP is configured in Site settings.
# Registered on ApplicationMailer so password resets and comment notices share the rule.
class SmtpDeliveryGuard
  def self.delivering_email(message)
    SmtpConfig.apply!

    unless SmtpConfig.configured?
      message.perform_deliveries = false
    end
  end
end
