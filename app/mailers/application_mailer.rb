class ApplicationMailer < ActionMailer::Base
  default from: -> { SiteSetting.current.smtp_from_address.presence || "from@example.com" }
  layout "mailer"

  register_interceptor SmtpDeliveryGuard
end
