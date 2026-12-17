require "test_helper"

class SmtpDeliveryGuardTest < ActiveSupport::TestCase
  setup do
    @settings = SiteSetting.current
    @settings.update!(
      smtp_host: "smtp.brevo.com",
      smtp_port: 587,
      smtp_username: "api-user",
      smtp_password: "api-key",
      smtp_from_address: "blog@example.com"
    )
    @previous_method = ActionMailer::Base.delivery_method
    @previous_smtp = ActionMailer::Base.smtp_settings.dup
  end

  teardown do
    ActionMailer::Base.delivery_method = @previous_method
    ActionMailer::Base.smtp_settings = @previous_smtp
  end

  test "rewraps message away from ActionMailer localhost:25 defaults" do
    # Simulate production: :smtp with gem defaults, Site SMTP never applied yet.
    ActionMailer::Base.delivery_method = :smtp
    ActionMailer::Base.smtp_settings = {
      address: "localhost",
      port: 25,
      domain: "localhost.localdomain",
      user_name: nil,
      password: nil,
      authentication: nil,
      enable_starttls_auto: true
    }

    message = CommentsMailer.test_message(to: "admin@example.com").message
    assert_equal "localhost", message.delivery_method.settings[:address]
    assert_equal 25, message.delivery_method.settings[:port]

    SmtpDeliveryGuard.delivering_email(message)

    settings = message.delivery_method.settings
    assert_equal "smtp.brevo.com", settings[:address]
    assert_equal 587, settings[:port]
    assert_equal "api-user", settings[:user_name]
    assert_equal "api-key", settings[:password]
    assert_equal SmtpConfig::OPEN_TIMEOUT, settings[:open_timeout]
    assert_equal SmtpConfig::READ_TIMEOUT, settings[:read_timeout]
    assert message.perform_deliveries
  end

  test "suppresses delivery when smtp is not configured" do
    @settings.update!(smtp_host: nil, smtp_from_address: nil, email_delivery: "smtp")
    ActionMailer::Base.delivery_method = :smtp

    message = CommentsMailer.test_message(to: "admin@example.com").message
    SmtpDeliveryGuard.delivering_email(message)

    assert_not message.perform_deliveries
  end

  test "rewraps message for http api delivery" do
    @settings.update!(
      email_delivery: "http_api",
      email_api_provider: "resend",
      email_api_key: "re_key",
      smtp_from_address: "blog@example.com",
      smtp_host: "smtp.example.com",
      smtp_port: 587,
      smtp_username: "u",
      smtp_password: "p"
    )
    ActionMailer::Base.delivery_method = :smtp
    ActionMailer::Base.smtp_settings = { address: "localhost", port: 25 }

    message = CommentsMailer.test_message(to: "admin@example.com").message
    SmtpDeliveryGuard.delivering_email(message)

    assert_kind_of HttpEmailDeliveryMethod, message.delivery_method
    assert_not_kind_of Mail::SMTP, message.delivery_method
    settings = message.delivery_method.settings
    assert_equal "resend", settings[:provider]
    assert_equal "re_key", settings[:api_key]
    assert message.perform_deliveries
  end

  test "smtp mode ignores saved api key and uses only smtp" do
    @settings.update!(
      email_delivery: "smtp",
      email_api_provider: "resend",
      email_api_key: "re_should_not_send",
      smtp_host: "smtp.example.com",
      smtp_port: 587,
      smtp_username: "u",
      smtp_password: "p",
      smtp_from_address: "blog@example.com"
    )
    ActionMailer::Base.delivery_method = :http_email
    ActionMailer::Base.http_email_settings = { provider: "resend", api_key: "stale" }

    message = CommentsMailer.test_message(to: "admin@example.com").message
    SmtpDeliveryGuard.delivering_email(message)

    assert_kind_of Mail::SMTP, message.delivery_method
    assert_not_kind_of HttpEmailDeliveryMethod, message.delivery_method
    assert_equal "smtp.example.com", message.delivery_method.settings[:address]
    assert_equal 587, message.delivery_method.settings[:port]
  end
end

