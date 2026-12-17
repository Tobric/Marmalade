require "test_helper"

class NewsletterSettingsTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as(@user)
    @settings = SiteSetting.current
    @settings.update!(
      newsletter_api_url: nil,
      newsletter_api_key: nil,
      newsletter_list_id: nil,
      newsletter_http_method: "PUT",
      newsletter_auth_header: "Authorization",
      newsletter_auth_value_template: "Bearer {{api_key}}",
      newsletter_json_body: SiteSetting::DEFAULT_NEWSLETTER_JSON_BODY,
      newsletter_success_message: SiteSetting::DEFAULT_NEWSLETTER_SUCCESS,
      newsletter_error_message: SiteSetting::DEFAULT_NEWSLETTER_ERROR
    )
    Theme.ensure_bundled!
    Newsletter::HttpSubscribe.request_handler = nil
  end

  teardown do
    Newsletter::HttpSubscribe.request_handler = nil
  end

  test "admin can save newsletter settings" do
    patch admin_settings_path, params: {
      section: "newsletter",
      site_setting: {
        name: @settings.name,
        active_theme_key: @settings.active_theme_key,
        newsletter_api_url: "https://api.emailoctopus.com/lists/{{list_id}}/contacts",
        newsletter_api_key: "eo-key",
        newsletter_list_id: "list-1",
        newsletter_http_method: "PUT",
        newsletter_auth_header: "Authorization",
        newsletter_auth_value_template: "Bearer {{api_key}}",
        newsletter_json_body: "{\"email_address\":\"{{email}}\",\"status\":\"subscribed\"}",
        newsletter_success_message: "Thanks!",
        newsletter_error_message: "Nope."
      }
    }

    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url
    @settings.reload
    assert_equal "https://api.emailoctopus.com/lists/{{list_id}}/contacts", @settings.newsletter_api_url
    assert_equal "eo-key", @settings.newsletter_api_key
    assert_equal "list-1", @settings.newsletter_list_id
    assert_equal "PUT", @settings.newsletter_http_method
    assert_equal "Thanks!", @settings.newsletter_success_message
  end

  test "blank api key on update keeps existing key" do
    @settings.update!(
      newsletter_api_url: "https://example.com/subscribe",
      newsletter_api_key: "keep-me"
    )

    patch admin_settings_path, params: {
      section: "newsletter",
      site_setting: {
        name: @settings.name,
        active_theme_key: @settings.active_theme_key,
        newsletter_api_url: "https://example.com/subscribe",
        newsletter_api_key: ""
      }
    }

    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url
    assert_equal "keep-me", @settings.reload.newsletter_api_key
  end

  test "public form is hidden until configured and works when configured" do
    get root_path
    assert_response :success
    assert_not_includes response.body, "id=\"newsletter\""

    @settings.update!(
      newsletter_api_url: "https://api.emailoctopus.com/lists/{{list_id}}/contacts",
      newsletter_api_key: "eo-key",
      newsletter_list_id: "list-1",
      newsletter_http_method: "PUT"
    )

    get root_path
    assert_response :success
    assert_includes response.body, "id=\"newsletter\""
    assert_includes response.body, "action=\"/newsletter\""
    assert_includes response.body, "name=\"email\""
  end

  test "signup posts to generic http adapter and redirects with status" do
    @settings.update!(
      newsletter_api_url: "https://api.emailoctopus.com/lists/{{list_id}}/contacts",
      newsletter_api_key: "eo-key",
      newsletter_list_id: "list-1",
      newsletter_http_method: "PUT",
      newsletter_success_message: "Thanks. You are subscribed."
    )

    Newsletter::HttpSubscribe.request_handler = ->(**_kwargs) { Struct.new(:code).new("200") }

    post newsletter_path, params: {
      email: "reader@example.com",
      redirect_to: root_path,
      website: ""
    }

    assert_redirected_to "#{root_path}?newsletter=success#newsletter"
    follow_redirect!
    assert_includes response.body, "Thanks. You are subscribed."
  end


  test "invalid email redirects with invalid status" do
    @settings.update!(
      newsletter_api_url: "https://example.com/subscribe",
      newsletter_api_key: "key"
    )

    post newsletter_path, params: {
      email: "bad",
      redirect_to: root_path,
      website: ""
    }

    assert_redirected_to "#{root_path}?newsletter=invalid#newsletter"
    follow_redirect!
    assert_match(/valid email/i, response.body)
  end

  test "honeypot pretends success without calling provider" do
    @settings.update!(
      newsletter_api_url: "https://example.com/subscribe",
      newsletter_api_key: "key"
    )

    called = false
    Newsletter::HttpSubscribe.request_handler = ->(**_kwargs) {
      called = true
      Struct.new(:code).new("200")
    }

    post newsletter_path, params: {
      email: "bot@example.com",
      redirect_to: root_path,
      website: "http://spam.test"
    }

    assert_not called
    assert_redirected_to "#{root_path}?newsletter=success#newsletter"
  end
end
