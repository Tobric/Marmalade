require "test_helper"

class SiteDropTest < ActiveSupport::TestCase
  setup do
    Theme.ensure_bundled!
    @settings = SiteSetting.current
    @settings.update!(name: "Brand Name", title: "")
    @view = Class.new {
      include Rails.application.routes.url_helpers
      def default_url_options
        { host: "www.example.com" }
      end
    }.new
  end

  test "name is brand and title falls back to name" do
    drop = SiteDrop.new(@settings, view_context: @view)
    assert_equal "Brand Name", drop.name
    assert_equal "Brand Name", drop.title
  end

  test "title uses document title when set" do
    @settings.update!(title: "Document Title")
    drop = SiteDrop.new(@settings, view_context: @view)
    assert_equal "Brand Name", drop.name
    assert_equal "Document Title", drop.title
  end
end
