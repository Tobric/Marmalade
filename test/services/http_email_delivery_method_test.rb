require "test_helper"

class HttpEmailDeliveryMethodTest < ActiveSupport::TestCase
  setup do
    @previous_handler = HttpEmailDeliveryMethod.request_handler
    @mail = Mail.new do
      from "Blog <blog@example.com>"
      to "Admin <admin@example.com>"
      subject "Hello"
      body "Plain body"
    end
  end

  teardown do
    HttpEmailDeliveryMethod.request_handler = @previous_handler
  end

  test "resend builds bearer json request" do
    captured = nil
    HttpEmailDeliveryMethod.request_handler = ->(spec) {
      captured = spec
      stub_response("201", '{"id":"msg_1"}')
    }

    HttpEmailDeliveryMethod.new(
      provider: "resend",
      api_key: "re_test",
      from: "blog@example.com",
      sender_name: "Marmalade"
    ).deliver!(@mail)

    assert_equal URI("https://api.resend.com/emails"), captured[:uri]
    assert_equal "Bearer re_test", captured[:headers]["Authorization"]
    body = JSON.parse(captured[:body])
    assert_equal "Blog <blog@example.com>", body["from"]
    assert_equal [ "admin@example.com" ], body["to"]
    assert_equal "Hello", body["subject"]
    assert_equal "Plain body", body["text"]
  end

  test "brevo builds api-key json request" do
    captured = nil
    HttpEmailDeliveryMethod.request_handler = ->(spec) {
      captured = spec
      stub_response("201", '{"messageId":"1"}')
    }

    HttpEmailDeliveryMethod.new(
      provider: "brevo",
      api_key: "xkeysib-test",
      from: "blog@example.com"
    ).deliver!(@mail)

    assert_equal URI("https://api.brevo.com/v3/smtp/email"), captured[:uri]
    assert_equal "xkeysib-test", captured[:headers]["api-key"]
    body = JSON.parse(captured[:body])
    assert_equal "blog@example.com", body["sender"]["email"]
    assert_equal "admin@example.com", body["to"].first["email"]
  end

  test "sendgrid builds personalizations payload" do
    captured = nil
    HttpEmailDeliveryMethod.request_handler = ->(spec) {
      captured = spec
      stub_response("202", "")
    }

    HttpEmailDeliveryMethod.new(
      provider: "sendgrid",
      api_key: "sg.test",
      from: "blog@example.com"
    ).deliver!(@mail)

    assert_equal URI("https://api.sendgrid.com/v3/mail/send"), captured[:uri]
    body = JSON.parse(captured[:body])
    assert_equal "blog@example.com", body["from"]["email"]
    assert_equal "admin@example.com", body["personalizations"].first["to"].first["email"]
  end

  test "mailgun builds form post with domain from from-address" do
    captured = nil
    HttpEmailDeliveryMethod.request_handler = ->(spec) {
      captured = spec
      stub_response("200", '{"id":"mg"}')
    }

    HttpEmailDeliveryMethod.new(
      provider: "mailgun",
      api_key: "key-test",
      from: "blog@example.com"
    ).deliver!(@mail)

    assert_equal URI("https://api.mailgun.net/v3/example.com/messages"), captured[:uri]
    assert_equal({ user: "api", password: "key-test" }, captured[:basic_auth])
    assert_equal "Blog <blog@example.com>", captured[:form]["from"]
    assert_match(/admin@example.com/, captured[:form]["to"])
  end

  test "raises on provider error response" do
    HttpEmailDeliveryMethod.request_handler = ->(_spec) { stub_response("401", '{"message":"unauthorized"}') }

    error = assert_raises(RuntimeError) do
      HttpEmailDeliveryMethod.new(
        provider: "resend",
        api_key: "bad",
        from: "blog@example.com"
      ).deliver!(@mail)
    end
    assert_match(/resend API HTTP 401/, error.message)
  end

  private

  def stub_response(code, body)
    Net::HTTPResponse.send(:response_class, code).new("1.1", code, "OK").tap do |response|
      response.instance_variable_set(:@read, true)
      response.instance_variable_set(:@body, body)
    end
  end
end
