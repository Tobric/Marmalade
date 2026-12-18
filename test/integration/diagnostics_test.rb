require "test_helper"

class DiagnosticsTest < ActionDispatch::IntegrationTest
  setup do
    Themes::RenderDiagnostics.clear!
  end

  teardown do
    Themes::RenderDiagnostics.clear!
  end

  test "diagnostics is 404 when token env is unset" do
    without_diagnostics_token do
      get marmalade_diagnostics_path, params: { token: "anything" }
      assert_response :not_found
    end
  end

  test "diagnostics is 404 with wrong token" do
    with_diagnostics_token("secret-token") do
      get marmalade_diagnostics_path, params: { token: "wrong" }
      assert_response :not_found
    end
  end

  test "diagnostics returns plain text with theme and recent errors" do
    with_diagnostics_token("secret-token") do
      Themes::RenderDiagnostics.record!(
        Liquid::MemoryError.new("Memory limits exceeded"),
        template: "home",
        path: "/"
      )

      get marmalade_diagnostics_path, params: { token: "secret-token" }
      assert_response :success
      assert_includes response.content_type, "text/plain"
      body = response.body
      assert_includes body, "Marmalade diagnostics"
      assert_includes body, "theme.key="
      assert_includes body, "Liquid::MemoryError"
      assert_includes body, "Memory limits exceeded"
      assert_includes body, "template=home"
      assert_includes body, "path=/"
    end
  end

  test "theme render failure records into diagnostics ring" do
    with_diagnostics_token("secret-token") do
      Theme.ensure_bundled!
      original = Themes::Renderer.method(:render)
      Themes::Renderer.define_singleton_method(:render) do |*|
        raise Liquid::MemoryError, "Memory limits exceeded"
      end

      begin
        get root_path
        assert_response :internal_server_error
      ensure
        Themes::Renderer.define_singleton_method(:render, original)
      end

      get marmalade_diagnostics_path, params: { token: "secret-token" }
      assert_response :success
      assert_includes response.body, "Liquid::MemoryError"
      assert_includes response.body, "template=home"
    end
  end

  private

  def with_diagnostics_token(token)
    key = Themes::RenderDiagnostics::TOKEN_ENV
    previous = ENV[key]
    ENV[key] = token
    yield
  ensure
    if previous.nil?
      ENV.delete(key)
    else
      ENV[key] = previous
    end
  end

  def without_diagnostics_token(&block)
    with_diagnostics_token(nil, &block)
  end
end
