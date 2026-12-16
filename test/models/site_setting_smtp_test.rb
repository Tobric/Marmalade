require "test_helper"

class SiteSettingSmtpTest < ActiveSupport::TestCase
  setup do
    @settings = SiteSetting.current
  end

  test "smtp secrets are encrypted at rest" do
    @settings.update!(
      smtp_host: "smtp.example.com",
      smtp_port: 587,
      smtp_username: "relay-user",
      smtp_password: "super-secret",
      smtp_from_address: "blog@example.com"
    )

    raw = SiteSetting.connection.select_one(
      "SELECT smtp_username, smtp_password FROM site_settings WHERE id = #{@settings.id}"
    )

    assert_not_equal "relay-user", raw["smtp_username"]
    assert_not_equal "super-secret", raw["smtp_password"]
    assert_includes raw["smtp_username"], '{"p":'
    assert_includes raw["smtp_password"], '{"p":'

    @settings.reload
    assert_equal "relay-user", @settings.smtp_username
    assert_equal "super-secret", @settings.smtp_password
    assert @settings.smtp_configured?
    assert @settings.smtp_password_set?
  end

  test "smtp is not configured until host and from are both set" do
    @settings.update!(smtp_host: "", smtp_from_address: "")
    assert_not @settings.smtp_configured?

    assert_raises(ActiveRecord::RecordInvalid) do
      @settings.update!(smtp_host: "smtp.example.com", smtp_from_address: "")
    end
  end
end
