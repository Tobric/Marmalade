require "test_helper"

class PostTest < ActiveSupport::TestCase
  test "stores rich text body and syncs body_html on save" do
    post = Post.create!(
      title: "Hello",
      body: "<h1>Title</h1><p><script>alert(1)</script><strong>bold</strong></p>",
      status: "draft"
    )

    assert_includes post.body_html, "<strong>bold</strong>"
    assert_not_includes post.body_html, "<script>"
    assert post.body.present?
  end

  test "generates unique slug from title with suffix on collision" do
    Post.create!(title: "Same Title", body: "<p>a</p>", status: "draft")
    second = Post.create!(title: "Same Title", body: "<p>b</p>", status: "draft")

    assert_equal "same-title", Post.order(:id).first.slug
    assert_equal "same-title-2", second.slug
  end

  test "rejects reserved slugs for custom values" do
    post = Post.new(title: "X", slug: "admin", body: "<p>hi</p>", status: "draft")

    assert_not post.valid?
    assert_includes post.errors[:slug], "is reserved"
  end

  test "rejects random as a reserved slug" do
    post = Post.new(title: "X", slug: "random", body: "<p>hi</p>", status: "draft")

    assert_not post.valid?
    assert_includes post.errors[:slug], "is reserved"
  end

  test "reserved titles auto-suffix when slug is generated" do
    post = Post.create!(title: "Feed", body: "<p>hi</p>", status: "draft")
    assert_equal "feed-2", post.slug
  end

  test "custom slug collision returns a clear uniqueness error" do
    Post.create!(title: "One", slug: "taken", body: "<p>a</p>", status: "draft")
    post = Post.new(title: "Two", slug: "taken", body: "<p>b</p>", status: "draft")

    assert_not post.valid?
    assert_includes post.errors[:slug], "has already been taken"
  end

  test "records slug history when slug changes" do
    post = Post.create!(title: "Original", slug: "original", body: "<p>a</p>", status: "draft")
    post.update!(slug: "renamed")

    assert_equal "renamed", post.slug
    assert_equal [ "original" ], post.slug_histories.pluck(:slug)
  end

  test "slug history blocks other posts from reusing an old slug" do
    post = Post.create!(title: "Original", slug: "original", body: "<p>a</p>", status: "draft")
    post.update!(slug: "renamed")

    other = Post.new(title: "Other", slug: "original", body: "<p>b</p>", status: "draft")
    assert_not other.valid?
    assert_includes other.errors[:slug], "has already been taken"
  end

  test "SEO helpers fall back to title and excerpt" do
    post = Post.create!(
      title: "Sea Breeze",
      body: "<p>A short walk along the shore at dusk.</p>",
      status: "draft"
    )

    assert_equal "Sea Breeze", post.effective_seo_title
    assert_includes post.effective_seo_description, "short walk"
  end

  test "persists excerpt columns when body_html changes" do
    Theme.ensure_bundled!
    Theme.active.update_settings!("excerpt_word_limit" => 5)

    post = Post.create!(
      title: "Excerpted",
      body: "<p>One two three four five. Six seven eight nine ten eleven twelve.</p>",
      status: "published",
      published_at: Time.current
    )

    assert post.excerpt_html.present?
    assert_equal true, post.excerpt_has_more
    assert_equal 5, post.excerpt_word_limit
    assert_includes post.excerpt_html, "One"
    assert_not_includes post.excerpt_html, "twelve"
  end

  test "body_plain_text prefers denormalized body_html without ActionText" do
    post = Post.create!(
      title: "Plain",
      body: "<p>Hello <strong>there</strong></p>",
      status: "draft"
    )
    post.update_columns(body_html: "<p>Cached html only</p>")
    post.reload
    # Avoid loading rich text — plain text must come from body_html.
    assert_equal "Cached html only", post.body_plain_text.gsub(/\s+/, " ").strip
  end

  test "title-only save leaves body_html unchanged" do
    post = Post.create!(
      title: "Stable Body",
      body: "<p>Unchanged copy</p>",
      status: "published",
      published_at: Time.current
    )
    html_before = post.body_html

    assert_no_changes -> { post.reload.body_html } do
      post.update!(title: "Stable Body Renamed")
    end
    assert_equal html_before, post.body_html
  end


  test "sets sort_at from published_at for listing order" do
    post = Post.create!(
      title: "Sorted",
      body: "<p>x</p>",
      status: "published",
      published_at: Time.zone.parse("2024-06-01 12:00:00")
    )
    assert_equal post.published_at, post.sort_at
  end


  test "published posts require published_at and get a default" do
    post = Post.create!(title: "Live", body: "<p>now</p>", status: "published")
    assert post.published_at.present?
    assert post.publicly_visible?
  end

  test "scheduled posts require a future published_at" do
    post = Post.new(
      title: "Later",
      body: "<p>soon</p>",
      status: "scheduled",
      published_at: 1.hour.ago
    )
    assert_not post.valid?
    assert_includes post.errors[:published_at], "must be in the future for scheduled posts"
  end
end
