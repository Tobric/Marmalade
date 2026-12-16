require "test_helper"

class PostDropTest < ActiveSupport::TestCase
  setup do
    Theme.ensure_bundled!
    @settings = SiteSetting.current
    @theme = Theme.active
    @view = Class.new {
      include Rails.application.routes.url_helpers
      def default_url_options
        { host: "www.example.com" }
      end
    }.new
    @post = Post.create!(
      title: "Drop Cover",
      slug: "drop-cover",
      body_markdown: "Hello",
      status: "published",
      published_at: Time.current
    )
  end

  teardown do
    Current.session = nil
  end

  test "edit_url is blank without a signed-in session" do
    drop = PostDrop.new(@post, view_context: @view, settings: @settings, theme: @theme, singular: true)
    assert_nil drop.edit_url
  end

  test "edit_url points at admin edit when signed in" do
    Current.session = users(:one).sessions.create!
    drop = PostDrop.new(@post, view_context: @view, settings: @settings, theme: @theme, singular: true)
    assert_equal "/admin/posts/#{@post.id}/edit", drop.edit_url
  end
end
