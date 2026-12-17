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
    assert_match(/SMTP test/, mail.subject)
  end

  test "send test email is blocked when smtp missing" do
    assert_no_emails do
      post test_email_admin_settings_path
    end
    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url
    follow_redirect!
    assert_match(/Configure SMTP/, flash[:alert].to_s + response.body)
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
