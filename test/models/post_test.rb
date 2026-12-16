require "test_helper"

class PostTest < ActiveSupport::TestCase
  test "renders and sanitises markdown on save" do
    post = Post.create!(
      title: "Hello",
      body_markdown: "# Title\n\n<script>alert(1)</script>\n\n**bold**",
      status: "draft"
    )

    assert_includes post.body_html, "<strong>bold</strong>"
    assert_not_includes post.body_html, "<script>"
  end

  test "generates unique slug from title with suffix on collision" do
    Post.create!(title: "Same Title", body_markdown: "a", status: "draft")
    second = Post.create!(title: "Same Title", body_markdown: "b", status: "draft")

    assert_equal "same-title", Post.order(:id).first.slug
    assert_equal "same-title-2", second.slug
  end

  test "rejects reserved slugs for custom values" do
    post = Post.new(title: "X", slug: "admin", body_markdown: "hi", status: "draft")

    assert_not post.valid?
    assert_includes post.errors[:slug], "is reserved"
  end

  test "rejects random as a reserved slug" do
    post = Post.new(title: "X", slug: "random", body_markdown: "hi", status: "draft")

    assert_not post.valid?
    assert_includes post.errors[:slug], "is reserved"
  end

  test "reserved titles auto-suffix when slug is generated" do
    post = Post.create!(title: "Feed", body_markdown: "hi", status: "draft")
    assert_equal "feed-2", post.slug
  end

  test "custom slug collision returns a clear uniqueness error" do
    Post.create!(title: "One", slug: "taken", body_markdown: "a", status: "draft")
    post = Post.new(title: "Two", slug: "taken", body_markdown: "b", status: "draft")

    assert_not post.valid?
    assert_includes post.errors[:slug], "has already been taken"
  end

  test "records slug history when slug changes" do
    post = Post.create!(title: "Original", slug: "original", body_markdown: "a", status: "draft")
    post.update!(slug: "renamed")

    assert_equal "renamed", post.slug
    assert_equal [ "original" ], post.slug_histories.pluck(:slug)
  end

  test "slug history blocks other posts from reusing an old slug" do
    post = Post.create!(title: "Original", slug: "original", body_markdown: "a", status: "draft")
    post.update!(slug: "renamed")

    other = Post.new(title: "Other", slug: "original", body_markdown: "b", status: "draft")
    assert_not other.valid?
    assert_includes other.errors[:slug], "has already been taken"
  end

  test "SEO helpers fall back to title and excerpt" do
    post = Post.create!(
      title: "Sea Breeze",
      body_markdown: "A short walk along the shore at dusk.",
      status: "draft"
    )

    assert_equal "Sea Breeze", post.effective_seo_title
    assert_includes post.effective_seo_description, "short walk"
  end

  test "published posts require published_at and get a default" do
    post = Post.create!(title: "Live", body_markdown: "now", status: "published")
    assert post.published_at.present?
    assert post.publicly_visible?
  end

  test "scheduled posts require a future published_at" do
    post = Post.new(
      title: "Later",
      body_markdown: "soon",
      status: "scheduled",
      published_at: 1.hour.ago
    )
    assert_not post.valid?
    assert_includes post.errors[:published_at], "must be in the future for scheduled posts"
  end

  test "rejects YAML frontmatter in body markdown" do
    post = Post.new(
      title: "Nope",
      slug: "nope",
      body_markdown: "---\ntitle: X\n---\n\nHello",
      status: "draft"
    )
    assert_not post.valid?
    assert_includes post.errors[:body_markdown], "must not contain YAML frontmatter"
  end
end

