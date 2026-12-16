require "test_helper"

class Newsletter::HttpSubscribeTest < ActiveSupport::TestCase
  setup do
    @settings = SiteSetting.current
    @settings.update!(
      newsletter_api_url: "https://api.emailoctopus.com/lists/{{list_id}}/contacts",
      newsletter_api_key: "eo-secret",
      newsletter_list_id: "list-uuid-1",
      newsletter_http_method: "PUT",
      newsletter_auth_header: "Authorization",
      newsletter_auth_value_template: "Bearer {{api_key}}",
      newsletter_json_body: "{\"email_address\":\"{{email}}\",\"status\":\"subscribed\"}"
    )
    Newsletter::HttpSubscribe.request_handler = nil
  end

  teardown do
    Newsletter::HttpSubscribe.request_handler = nil
  end

  test "rejects invalid email without calling the network" do
    result = Newsletter::HttpSubscribe.call(email: "not-an-email", settings: @settings)
    assert_not result.success?
    assert_equal :invalid, result.status
  end

  test "rejects when not configured" do
    @settings.update!(newsletter_api_url: "", newsletter_api_key: nil)
    result = Newsletter::HttpSubscribe.call(email: "ada@example.com", settings: @settings)
    assert_not result.success?
    assert_equal :error, result.status
  end

  test "renders templates and treats 2xx as success" do
    captured = {}
    Newsletter::HttpSubscribe.request_handler = ->(**kwargs) {
      captured.replace(kwargs)
      Struct.new(:code).new("200")
    }

    result = Newsletter::HttpSubscribe.call(email: "Ada@Example.com", settings: @settings)
    assert result.success?
    assert_equal :success, result.status

    assert_equal "https://api.emailoctopus.com/lists/list-uuid-1/contacts", captured[:url]
    assert_equal "PUT", captured[:method]
    assert_equal "Authorization", captured[:auth_header]
    assert_equal "Bearer eo-secret", captured[:auth_value]
    assert_equal "{\"email_address\":\"ada@example.com\",\"status\":\"subscribed\"}", captured[:body]
  end

  test "escapes email characters inside JSON body" do
    captured = {}
    Newsletter::HttpSubscribe.request_handler = ->(**kwargs) {
      captured.replace(kwargs)
      Struct.new(:code).new("201")
    }

    result = Newsletter::HttpSubscribe.call(email: "ada+news@example.com", settings: @settings)
    assert result.success?

    parsed = JSON.parse(captured[:body])
    assert_equal "ada+news@example.com", parsed["email_address"]
  end

  test "non-2xx provider response is an error" do
    Newsletter::HttpSubscribe.request_handler = ->(**_kwargs) { Struct.new(:code).new("422") }

    result = Newsletter::HttpSubscribe.call(email: "ada@example.com", settings: @settings)
    assert_not result.success?
    assert_equal :error, result.status
    assert_match(/422/, result.error)
  end

  test "rejects invalid JSON body template" do
    @settings.update!(newsletter_json_body: "{not-json {{email}}")
    result = Newsletter::HttpSubscribe.call(email: "ada@example.com", settings: @settings)
    assert_not result.success?
    assert_match(/valid JSON/i, result.error)
  end

  test "normalizes emailoctopus host-only url at call time" do
    @settings.update_columns(
      newsletter_api_url: "https://api.emailoctopus.com/",
      newsletter_http_method: "PUT"
    )

    captured = {}
    Newsletter::HttpSubscribe.request_handler = ->(**kwargs) {
      captured.replace(kwargs)
      Struct.new(:code).new("200")
    }

    result = Newsletter::HttpSubscribe.call(email: "ada@example.com", settings: @settings.reload)
    assert result.success?
    assert_equal "https://api.emailoctopus.com/lists/list-uuid-1/contacts", captured[:url]
  end
end
