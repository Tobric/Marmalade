require "test_helper"

class Themes::RendererTest < ActiveSupport::TestCase
  setup do
    Theme.ensure_bundled!
    @settings = SiteSetting.current
    @settings.update!(name: "Render Lab")
    @view = Class.new {
      include Rails.application.routes.url_helpers
      include ThemeHelper
      def default_url_options
        { host: "www.example.com" }
      end
    }.new
  end

  test "renders home through layout with site chrome" do
    post = Post.create!(
      title: "Lab Post",
      slug: "lab-post",
      body_markdown: "Sentence one. Sentence two is longer.",
      status: "published",
      published_at: Time.current
    )

    theme = Theme.active
    html = Themes::Renderer.render(
      "home",
      assigns: {
        "site" => SiteDrop.new(@settings, view_context: @view),
        "theme" => ThemeDrop.new(theme),
        "page" => RequestDrop.new(
          "title" => "Home",
          "is_home" => true,
          "schema_type" => "ProfilePage",
          "body_class" => "home"
        ),
        "posts" => [ PostDrop.new(post, view_context: @view, settings: @settings, theme: theme) ],
        "pagination" => PaginationDrop.new(page: 1, per_page: 5, total: 1, base_path: "/"),
        "comments" => CommentsDrop.new,
        "feed" => { "url" => "/feed/entries", "offset" => 5, "per_page" => 3, "has_more" => false }
      }
    )

    assert_includes html, "Render Lab"
    assert_includes html, "Lab Post"
    assert_includes html, "id=\"header\""
    assert_includes html, "&copy; #{Time.current.year} Render Lab"
  end
end
