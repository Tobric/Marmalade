require "test_helper"

class FeedsSitemapRobotsTest < ActionDispatch::IntegrationTest
  setup do
    @settings = SiteSetting.current
    @settings.update!(name: "Marmalade Test", description: "A test blog", sitemap_enabled: true)

    @visible = Post.create!(
      title: "Visible Post",
      slug: "visible-post",
      body_markdown: "Hello **world**",
      status: "published",
      published_at: Time.current
    )
    @excluded = Post.create!(
      title: "Excluded Post",
      slug: "excluded-post",
      body_markdown: "Secret",
      status: "published",
      published_at: Time.current,
      exclude_from_sitemap: true
    )
    Post.create!(
      title: "Draft Post",
      slug: "draft-post",
      body_markdown: "Nope",
      status: "draft"
    )
  end

  test "atom feed lists published posts only" do
    get feed_path(format: :atom)
    assert_response :success
    assert_equal "application/atom+xml; charset=utf-8", response.media_type + "; charset=utf-8"
    assert_includes response.body, "Visible Post"
    assert_includes response.body, "Excluded Post"
    assert_not_includes response.body, "Draft Post"
    assert_includes response.body, post_url("visible-post")
  end

  test "sitemap includes public posts and respects exclude_from_sitemap" do
    get sitemap_path(format: :xml)
    assert_response :success
    assert_includes response.body, root_url
    assert_includes response.body, post_url("visible-post")
    assert_not_includes response.body, post_url("excluded-post")
    assert_not_includes response.body, post_url("draft-post")
  end

  test "sitemap returns 404 when disabled in site settings" do
    @settings.update!(sitemap_enabled: false)
    get sitemap_path(format: :xml)
    assert_response :not_found
  end

  test "robots.txt references sitemap when enabled" do
    get robots_path
    assert_response :success
    assert_equal "text/plain; charset=utf-8", response.content_type
    assert_includes response.body, "User-agent: *"
    assert_includes response.body, "Sitemap: #{sitemap_url(format: :xml)}"
  end

  test "robots.txt omits sitemap when disabled" do
    @settings.update!(sitemap_enabled: false)
    get robots_path
    assert_response :success
    assert_not_includes response.body, "Sitemap:"
  end

  test "configured site_url drives absolute public URLs away from request host" do
    @settings.update!(site_url: "https://example.com")
    public_sitemap = sitemap_url(format: :xml, host: "example.com", protocol: "https", port: 443)
    public_feed = feed_url(format: :atom, host: "example.com", protocol: "https", port: 443)

    get post_path("visible-post"), headers: { "HOST" => "127.0.0.1:3000" }
    assert_response :success
    assert_includes response.body, 'href="https://example.com/visible-post"'
    assert_includes response.body, 'property="og:url" content="https://example.com/visible-post"'
    assert_includes response.body, "facebook.com/sharer/sharer.php?u=https%3A%2F%2Fexample.com%2Fvisible-post"
    assert_not_includes response.body, "127.0.0.1"
    assert_not_includes response.body, "example.com:3000"

    get sitemap_path(format: :xml), headers: { "HOST" => "127.0.0.1:3000" }
    assert_response :success
    assert_includes response.body, "<loc>https://example.com/</loc>"
    assert_includes response.body, "<loc>https://example.com/visible-post</loc>"
    assert_not_includes response.body, "127.0.0.1"

    get robots_path, headers: { "HOST" => "127.0.0.1:3000" }
    assert_response :success
    assert_includes response.body, "Sitemap: #{public_sitemap}"

    get feed_path(format: :atom), headers: { "HOST" => "127.0.0.1:3000" }
    assert_response :success
    assert_includes response.body, public_feed
    assert_includes response.body, 'href="https://example.com/"'
    assert_not_includes response.body, "127.0.0.1"
  ensure
    @settings.update!(site_url: "")
  end

  test "blank site_url keeps request host for absolute URLs" do
    @settings.update!(site_url: "")
    get robots_path, headers: { "HOST" => "127.0.0.1:3000" }
    assert_response :success
    assert_includes response.body, "Sitemap: #{sitemap_url(format: :xml)}"
    assert_includes response.body, "127.0.0.1:3000"
  end

  test "post page includes canonical and open graph tags" do
    jpeg = Base64.decode64(
      "/9j/4AAQSkZJRgABAQAAAQABAAD/2wCEAAkGBxAQEBUQEBAVFhUVFRUVFRUVFRUWFxUXFhUYHSggGBolGxUVITEhJSkrLi4uFx8zODMtNygtLisBCgoKDg0OGxAQGy0lHyUtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLf/AABEIAAEAAQMBIgACEQEDEQH/xAAbAAACAwEBAQAAAAAAAAAAAAADBAECBQYAB//EADkQAAIBAgQDBgQGAwAAAAAAAAECAwQRAAUSITFBBhMiUWEycYGRQrHBFCNSYnKh0fAVFjOS/8QAGQEAAwEBAQAAAAAAAAAAAAAAAQIDAAQF/8QAIhEAAgICAgMBAQEAAAAAAAAAAAECEQMhEjFBBFEiYZEy/9oADAMBAAIRAxEAPwDlwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAH/2Q=="
    )
    @visible.social_image.attach(
      io: StringIO.new(jpeg),
      filename: "share.jpg",
      content_type: "image/jpeg"
    )
    @visible.update!(
      seo_title: "SEO Visible",
      seo_description: "A social share description"
    )

    get post_path("visible-post")
    assert_response :success
    assert_includes response.body, 'rel="canonical"'
    assert_includes response.body, post_url("visible-post")
    assert_includes response.body, 'property="og:title"'
    assert_includes response.body, "SEO Visible"
    assert_includes response.body, 'property="og:description"'
    assert_includes response.body, "A social share description"
    assert_includes response.body, 'property="og:image"'
    assert_match %r{property="og:image" content="[^"]+/rails/active_storage/}, response.body
    assert_includes response.body, 'type="application/atom+xml"'
  end
end
