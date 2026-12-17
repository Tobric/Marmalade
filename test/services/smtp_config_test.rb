require "test_helper"

class SmtpConfigTest < ActiveSupport::TestCase
  setup do
    @settings = SiteSetting.current
    @settings.update!(
      smtp_host: "smtp.brevo.com",
      smtp_port: 587,
      smtp_username: "api-user",
      smtp_password: "api-key",
      smtp_from_address: "blog@example.com",
      site_url: "https://blog.example.com"
    )
  end

  test "smtp_settings_hash includes timeouts starttls and helo domain" do
    hash = SmtpConfig.smtp_settings_hash(@settings)

    assert_equal "smtp.brevo.com", hash[:address]
    assert_equal 587, hash[:port]
    assert_equal "blog.example.com", hash[:domain]
    assert_equal :plain, hash[:authentication]
    assert hash[:enable_starttls_auto]
    assert_equal 15, hash[:open_timeout]
    assert_equal 15, hash[:read_timeout]
  end

  test "helo_domain falls back to from address domain" do
    @settings.update!(site_url: "")
    assert_equal "example.com", SmtpConfig.helo_domain(@settings)
  end

  test "humanize_delivery_error explains railway smtp block on timeout" do
    error = Net::OpenTimeout.new("execution expired")
    message = SmtpConfig.humanize_delivery_error(error, @settings)

    assert_match(/execution expired/, message)
    assert_match(/smtp\.brevo\.com:587/, message)
    assert_match(/Outbound SMTP may be blocked/, message)
    assert_match(/HTTPS API/, message)
  end

  test "humanize_delivery_error keeps non-timeout messages compact" do
    error = StandardError.new("535 Authentication failed")
    message = SmtpConfig.humanize_delivery_error(error, @settings)

    assert_equal "535 Authentication failed (smtp.brevo.com:587)", message
  end

  test "http_email_settings_hash includes provider and api key" do
    @settings.update!(
      email_delivery: "http_api",
      email_api_provider: "resend",
      email_api_key: "re_secret",
      smtp_from_address: "blog@example.com"
    )

    hash = SmtpConfig.http_email_settings_hash(@settings)
    assert_equal "resend", hash[:provider]
    assert_equal "re_secret", hash[:api_key]
    assert_equal "blog@example.com", hash[:from]
  end

  test "humanize_delivery_error for http api mentions provider" do
    @settings.update!(
      email_delivery: "http_api",
      email_api_provider: "brevo",
      email_api_key: "key",
      smtp_from_address: "blog@example.com"
    )
    message = SmtpConfig.humanize_delivery_error(StandardError.new("boom"), @settings)
    assert_match(/brevo HTTPS API/, message)
  end

  test "apply! registers http_email delivery and sets settings without NoMethodError" do
    previous_method = ActionMailer::Base.delivery_method

    @settings.update!(
      email_delivery: "http_api",
      email_api_provider: "resend",
      email_api_key: "re_secret",
      smtp_from_address: "blog@example.com"
    )

    # Simulate a process where the initializer never defined http_email_settings=.
    if ActionMailer::Base.respond_to?(:http_email_settings=)
      ActionMailer::Base.singleton_class.send(:remove_method, :http_email_settings=)
      ActionMailer::Base.singleton_class.send(:remove_method, :http_email_settings)
    end
    assert_not ActionMailer::Base.respond_to?(:http_email_settings=)

    ActionMailer::Base.delivery_method = :smtp
    assert_nothing_raised { SmtpConfig.apply!(@settings) }
    assert ActionMailer::Base.respond_to?(:http_email_settings=)
    assert_equal :http_email, ActionMailer::Base.delivery_method
    assert_equal "re_secret", ActionMailer::Base.http_email_settings[:api_key]
    assert_equal "resend", ActionMailer::Base.http_email_settings[:provider]
  ensure
    ActionMailer::Base.delivery_method = previous_method
    SmtpConfig.ensure_http_email_delivery_method!
  end
end




