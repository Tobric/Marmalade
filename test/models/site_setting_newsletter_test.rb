require "test_helper"

class SiteSettingNewsletterTest < ActiveSupport::TestCase
  setup do
    @settings = SiteSetting.current
  end

  test "newsletter api key is encrypted at rest" do
    @settings.update!(
      newsletter_api_url: "https://api.emailoctopus.com/lists/{{list_id}}/contacts",
      newsletter_api_key: "super-secret-key",
      newsletter_list_id: "abc"
    )

    raw = SiteSetting.connection.select_one(
      "SELECT newsletter_api_key FROM site_settings WHERE id = #{@settings.id}"
    )

    assert_not_equal "super-secret-key", raw["newsletter_api_key"]
    assert_includes raw["newsletter_api_key"], '{"p":'

    @settings.reload
    assert_equal "super-secret-key", @settings.newsletter_api_key
    assert @settings.newsletter_configured?
    assert @settings.newsletter_api_key_set?
  end

  test "newsletter is not configured until url and key are both set" do
    @settings.update!(newsletter_api_url: "", newsletter_api_key: nil)
    assert_not @settings.newsletter_configured?

    assert_raises(ActiveRecord::RecordInvalid) do
      @settings.update!(newsletter_api_url: "https://example.com/subscribe", newsletter_api_key: "")
    end
  end

  test "emailoctopus host-only url expands to contacts path and put" do
    @settings.update!(
      newsletter_api_url: "https://api.emailoctopus.com/",
      newsletter_api_key: "eo-key",
      newsletter_list_id: "list-uuid",
      newsletter_http_method: "POST"
    )

    assert_equal SiteSetting::DEFAULT_EMAILOCTOPUS_API_URL, @settings.reload.newsletter_api_url
    assert_equal "PUT", @settings.newsletter_http_method
  end

  test "list id is required when url uses list_id placeholder" do
    assert_raises(ActiveRecord::RecordInvalid) do
      @settings.update!(
        newsletter_api_url: SiteSetting::DEFAULT_EMAILOCTOPUS_API_URL,
        newsletter_api_key: "eo-key",
        newsletter_list_id: ""
      )
    end
  end

  test "public messages map status keys" do
    @settings.update!(
      newsletter_success_message: "You're in.",
      newsletter_error_message: "Try later."
    )

    assert_equal "success", @settings.newsletter_public_message("success")["type"]
    assert_equal "You're in.", @settings.newsletter_public_message("success")["text"]
    assert_equal "error", @settings.newsletter_public_message("invalid")["type"]
    assert_match(/valid email/i, @settings.newsletter_public_message("invalid")["text"])
    assert_equal "Try later.", @settings.newsletter_public_message("error")["text"]
    assert_nil @settings.newsletter_public_message("other")
  end
end
