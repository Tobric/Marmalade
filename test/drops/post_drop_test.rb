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
      body: "Hello",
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

  test "summary previous and next are memoized on the drop" do
    older = Post.create!(
      title: "Older",
      slug: "older-neighbor",
      body: "<p>Older body</p>",
      status: "published",
      published_at: 2.hours.ago
    )
    newer = Post.create!(
      title: "Newer",
      slug: "newer-neighbor",
      body: "<p>Newer body</p>",
      status: "published",
      published_at: Time.current
    )
    @post.update!(published_at: 1.hour.ago, sort_at: 1.hour.ago)

    drop = PostDrop.new(@post, view_context: @view, settings: @settings, theme: @theme, singular: true)

    assert_same drop.summary, drop.summary
    assert_equal older.title, drop.previous["title"]
    assert_equal newer.title, drop.next["title"]
    assert_same drop.previous, drop.previous
    assert_same drop.next, drop.next
  end

  test "summary reads persisted excerpt columns" do
    @theme.update_settings!("excerpt_word_limit" => 4)
    @post.update!(body: "<p>Alpha beta gamma delta. Epsilon zeta eta theta iota.</p>")

    drop = PostDrop.new(@post.reload, view_context: @view, settings: @settings, theme: @theme.reload, singular: false)
    summary = drop.summary

    assert_equal @post.excerpt_html, summary["html"]
    assert_equal @post.excerpt_has_more, summary["has_more"]
    assert_equal true, summary["has_more"]
    assert_includes summary["html"], "Alpha"
    assert_not_includes summary["html"], "iota"
  end
end


