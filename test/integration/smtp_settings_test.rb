require "test_helper"

class SmtpSettingsTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as(@user)
    @settings = SiteSetting.current
    @settings.update!(smtp_host: nil, smtp_username: nil, smtp_password: nil, smtp_from_address: nil, smtp_port: 587)
    Theme.ensure_bundled!
  end

  test "admin can save smtp settings" do
    patch admin_settings_path, params: {
      section: "smtp",
      site_setting: {
        name: @settings.name,
        active_theme_key: @settings.active_theme_key,
        smtp_host: "smtp.brevo.com",
        smtp_port: 587,
        smtp_username: "api-user",
        smtp_password: "api-key",
        smtp_from_address: "hello@example.com"
      }
    }

    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url
    @settings.reload
    assert_equal "smtp.brevo.com", @settings.smtp_host
    assert_equal "api-user", @settings.smtp_username
    assert_equal "api-key", @settings.smtp_password
    assert_equal "hello@example.com", @settings.smtp_from_address
  end

  test "blank password on update keeps existing password" do
    @settings.update!(
      smtp_host: "smtp.example.com",
      smtp_from_address: "blog@example.com",
      smtp_password: "keep-me"
    )

    patch admin_settings_path, params: {
      section: "smtp",
      site_setting: {
        name: @settings.name,
        active_theme_key: @settings.active_theme_key,
        smtp_host: "smtp.example.com",
        smtp_port: 587,
        smtp_from_address: "blog@example.com",
        smtp_password: ""
      }
    }

    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url
    assert_equal "keep-me", @settings.reload.smtp_password
  end

  test "send test email delivers when smtp configured" do
    @settings.update!(
      smtp_host: "smtp.example.com",
      smtp_from_address: "blog@example.com",
      smtp_username: "u",
      smtp_password: "p"
    )

    assert_emails 1 do
      post test_email_admin_settings_path
    end
    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url
    follow_redirect!
    assert_match(/Test email sent/, flash[:notice].to_s + response.body)

    mail = ActionMailer::Base.deliveries.last
    assert_equal [ @user.email_address ], mail.to
    assert_match(/Email test/, mail.subject)
  end

  test "send test email is blocked when smtp missing" do
    assert_no_emails do
      post test_email_admin_settings_path
    end
    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url
    follow_redirect!
    assert_match(/Configure email delivery/, flash[:alert].to_s + response.body)
  end

  test "admin can save https api email settings" do
    patch admin_settings_path, params: {
      section: "smtp",
      site_setting: {
        name: @settings.name,
        active_theme_key: @settings.active_theme_key,
        email_delivery: "http_api",
        email_api_provider: "resend",
        email_api_key: "re_test_key",
        smtp_from_address: "hello@example.com",
        smtp_port: 587
      }
    }

    assert_response :redirect
    @settings.reload
    assert_equal "http_api", @settings.email_delivery
    assert_equal "resend", @settings.email_api_provider
    assert_equal "re_test_key", @settings.email_api_key
    assert @settings.email_configured?
    assert @settings.http_api_configured?
  end

  test "saving https api settings applies mailer config without 500" do
    previous_method = ActionMailer::Base.delivery_method
    # Exercise after_commit apply! the same way development does (not :test).
    ActionMailer::Base.delivery_method = :smtp
    if ActionMailer::Base.respond_to?(:http_email_settings=)
      ActionMailer::Base.singleton_class.send(:remove_method, :http_email_settings=)
      ActionMailer::Base.singleton_class.send(:remove_method, :http_email_settings)
    end

    patch admin_settings_path, params: {
      section: "smtp",
      site_setting: {
        name: @settings.name,
        active_theme_key: @settings.active_theme_key,
        email_delivery: "http_api",
        email_api_provider: "resend",
        email_api_key: "re_live_apply",
        smtp_from_address: "hello@example.com",
        smtp_port: 587
      }
    }

    assert_response :redirect
    assert_equal :http_email, ActionMailer::Base.delivery_method
    assert_equal "re_live_apply", ActionMailer::Base.http_email_settings[:api_key]
  ensure
    ActionMailer::Base.delivery_method = previous_method
    SmtpConfig.ensure_http_email_delivery_method!
  end



  test "blank email api key on update keeps existing key" do
    @settings.update!(
      email_delivery: "http_api",
      email_api_provider: "brevo",
      email_api_key: "keep-me",
      smtp_from_address: "blog@example.com"
    )

    patch admin_settings_path, params: {
      section: "smtp",
      site_setting: {
        name: @settings.name,
        active_theme_key: @settings.active_theme_key,
        email_delivery: "http_api",
        email_api_provider: "brevo",
        email_api_key: "",
        smtp_from_address: "blog@example.com",
        smtp_port: 587
      }
    }

    assert_response :redirect
    assert_equal "keep-me", @settings.reload.email_api_key
  end

  test "send test email via http api uses http_email delivery" do
    @settings.update!(
      email_delivery: "http_api",
      email_api_provider: "resend",
      email_api_key: "re_test",
      smtp_from_address: "blog@example.com"
    )

    captured = nil
    previous = HttpEmailDeliveryMethod.request_handler
    HttpEmailDeliveryMethod.request_handler = ->(spec) {
      captured = spec
      Net::HTTPResponse.send(:response_class, "200").new("1.1", "200", "OK").tap do |response|
        response.instance_variable_set(:@read, true)
        response.instance_variable_set(:@body, '{"id":"1"}')
      end
    }

    begin
      # Force non-:test delivery so the interceptor installs :http_email.
      previous_method = ActionMailer::Base.delivery_method
      ActionMailer::Base.delivery_method = :smtp
      post test_email_admin_settings_path
    ensure
      ActionMailer::Base.delivery_method = previous_method
      HttpEmailDeliveryMethod.request_handler = previous
    end

    assert_response :redirect
    follow_redirect!
    assert_match(/Test email sent/, flash[:notice].to_s + response.body)
    assert_equal URI("https://api.resend.com/emails"), captured[:uri]
    assert_equal "Bearer re_test", captured[:headers]["Authorization"]
  end


  test "send test email timeout flash suggests https api" do
    @settings.update!(
      smtp_host: "smtp.example.com",
      smtp_from_address: "blog@example.com",
      smtp_username: "u",
      smtp_password: "p"
    )

    original = ActionMailer::MessageDelivery.instance_method(:deliver_now)
    ActionMailer::MessageDelivery.define_method(:deliver_now) do |*|
      raise Net::OpenTimeout, "execution expired"
    end
    begin
      post test_email_admin_settings_path
    ensure
      ActionMailer::MessageDelivery.define_method(:deliver_now, original)
    end

    assert_response :redirect
    follow_redirect!
    body = flash[:alert].to_s + response.body
    assert_match(/Test email failed:.*execution expired/, body)
    assert_match(/Outbound SMTP may be blocked/, body)
    assert_match(/HTTPS API/, body)
    assert_no_match(/Railway/, body)
  end

  test "new comment enqueues notification only when smtp configured" do
    Theme.ensure_bundled!
    @settings.update!(comments_enabled: true, comments_approval_required: true)
    post_record = Post.create!(
      title: "Notify Me",
      slug: "notify-me",
      body: "Hi",
      status: "published",
      published_at: Time.current
    )

    assert_no_enqueued_emails do
      post post_comments_path(post_record.slug), params: {
        comment: { author_name: "Ada", body: "Hello inbox", website: "" }
      }
    end
    assert_equal 1, Comment.pending.count

    @settings.update!(
      smtp_host: "smtp.example.com",
      smtp_from_address: "blog@example.com"
    )

    assert_enqueued_emails 1 do
      post post_comments_path(post_record.slug), params: {
        comment: { author_name: "Bea", body: "Hello mail", website: "" }
      }
    end
    job_args = enqueued_jobs.last[:args] || enqueued_jobs.last["arguments"]
    assert_equal "CommentsMailer", job_args[0]
    assert_equal "new_comment", job_args[1]
  end

  test "password reset mail is suppressed until smtp is configured" do
    sign_out
    post passwords_path, params: { email_address: @user.email_address }
    assert_enqueued_emails 1

    perform_enqueued_jobs
    assert_equal 0, ActionMailer::Base.deliveries.size

    @settings.update!(
      smtp_host: "smtp.example.com",
      smtp_from_address: "blog@example.com"
    )

    post passwords_path, params: { email_address: @user.email_address }
    perform_enqueued_jobs
    assert_equal 1, ActionMailer::Base.deliveries.size
  end
end
