require "test_helper"

class SiteSettingSiteUrlTest < ActiveSupport::TestCase
  setup do
    @settings = SiteSetting.current
    @settings.update!(site_url: "")
    ENV.delete(SiteSetting::SITE_URL_ENV)
    Rails.application.routes.default_url_options.delete(:host)
    Rails.application.routes.default_url_options.delete(:protocol)
    Rails.application.routes.default_url_options.delete(:port)
  end

  teardown do
    ENV.delete(SiteSetting::SITE_URL_ENV)
    @settings&.update!(site_url: "")
    SiteSetting.apply_public_url_options!
  end

  test "configured_site_url prefers site setting over env" do
    ENV[SiteSetting::SITE_URL_ENV] = "https://from-env.example"
    @settings.update!(site_url: "https://example.com")

    assert_equal "https://example.com", SiteSetting.configured_site_url
    assert_equal(
      { host: "example.com", protocol: "https", port: 443 },
      SiteSetting.public_url_options
    )
  end

  test "configured_site_url falls back to MARMALADE_SITE_URL" do
    ENV[SiteSetting::SITE_URL_ENV] = "https://from-env.example"

    assert_equal "https://from-env.example", SiteSetting.configured_site_url
    assert_equal(
      { host: "from-env.example", protocol: "https", port: 443 },
      SiteSetting.public_url_options
    )
  end

  test "public_url_options blank when unset" do
    assert_nil SiteSetting.configured_site_url
    assert_equal({}, SiteSetting.public_url_options)
  end

  test "parse_url_options keeps non-default port" do
    assert_equal(
      { host: "127.0.0.1", protocol: "http", port: 3000 },
      SiteSetting.parse_url_options("http://127.0.0.1:3000")
    )
  end

  test "rejects invalid site_url" do
    @settings.site_url = "example.com"
    assert_not @settings.valid?
    assert_includes @settings.errors[:site_url].join, "absolute http(s) origin"

    @settings.site_url = "https://example.com/path"
    assert_not @settings.valid?
  end

  test "normalizes trailing slash and applies route defaults on save" do
    @settings.update!(site_url: "https://example.com/")

    assert_equal "https://example.com", @settings.reload.site_url
    assert_equal "example.com", Rails.application.routes.default_url_options[:host]
    assert_equal "https", Rails.application.routes.default_url_options[:protocol]
  end
end
