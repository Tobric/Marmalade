require "test_helper"

class ProfileAndSocialImagesTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @user = users(:one)
    sign_in_as(@user)
    Theme.ensure_bundled!
    @settings = SiteSetting.current
    @settings.update!(name: "Marmalade", active_theme_key: "default")
  end

  test "admin can upload a profile picture in site settings" do
    jpeg = tiny_jpeg_upload

    patch admin_settings_url, params: {
      section: "branding",
      site_setting: {
        name: "Marmalade",
        profile_image: jpeg
      }
    }
    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url

    @settings.reload
    assert @settings.profile_image.attached?
    assert_equal "test-upload.jpg", @settings.profile_image.filename.to_s

    get root_path
    assert_response :success
    assert_includes response.body, "site-profile-image"
    assert_match %r{/rails/active_storage/}, response.body
    assert_match %r{property="og:image" content="[^"]+/rails/active_storage/}, response.body

    # Catch-all 404 must not shadow Active Storage — broken URLs show alt as title text.
    blob_path = rails_blob_path(@settings.profile_image, only_path: true)
    get blob_path
    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_match %r{\Aimage/}, response.media_type
  end

  test "profile image img src stays same-origin when Site URL differs from request host" do
    @settings.profile_image.attach(
      io: StringIO.new(minimal_jpeg_bytes),
      filename: "profile.jpg",
      content_type: "image/jpeg"
    )
    @settings.update!(site_url: "https://example.com")

    get root_path
    assert_response :success

    img_srcs = response.body.scan(/class="site-profile-image"[^>]*src="([^"]+)"/).flatten
    assert_operator img_srcs.size, :>=, 1
    img_srcs.each do |src|
      assert_match %r{\A/rails/active_storage/}, src,
        "in-page profile img must be a relative Active Storage path, got #{src}"
      assert_no_match %r{\Ahttps?://}, src
      assert_not_includes src, "example.com"
    end

    og_image = response.body[/<meta property="og:image" content="([^"]+)">/, 1]
    assert_match %r{\Ahttps://example\.com/rails/active_storage/}, og_image
  end

  test "admin settings form labels profile picture without URL field" do
    get admin_settings_url
    assert_response :success
    assert_select "label[for=site_setting_profile_image]", text: "Profile picture"
    assert_select "input[type=file][name='site_setting[profile_image]'][accept='image/jpeg,image/png']"
    assert_select "input[name='site_setting[profile_image_alt]']"
    assert_select "[data-controller=image-preview]"
    assert_select "input[name='site_setting[profile_image_url]']", count: 0
  end

  test "profile picture alt persists and renders in liquid" do
    jpeg = tiny_jpeg_upload

    patch admin_settings_url, params: {
      section: "branding",
      site_setting: {
        name: "Marmalade",
        profile_image: jpeg,
        profile_image_alt: "Ada at the desk"
      }
    }
    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url

    @settings.reload
    assert_equal "Ada at the desk", @settings.profile_image_alt
    assert_equal "Ada at the desk", @settings.effective_profile_image_alt

    get root_path
    assert_response :success
    assert_includes response.body, 'alt="Ada at the desk"'
  end

  test "blank profile alt falls back to site name profile" do
    @settings.update!(name: "Coastal Blog", profile_image_alt: "")
    assert_equal "Coastal Blog profile", @settings.effective_profile_image_alt
  end

  test "admin post form uses social share image upload without OG label" do
    get new_admin_post_url
    assert_response :success
    assert_select "label[for=post_social_image]", text: "Social share image"
    assert_select "input[type=file][name='post[social_image]']"
    assert_select "[data-controller=image-preview]", minimum: 2
    assert_select "input[name='post[og_image]']", count: 0
    assert_no_match(/\bOG\b/, response.body)
  end

  test "active storage blob routes are not swallowed by the catch-all 404" do
    path = "/rails/active_storage/blobs/redirect/not-a-real-signed-id/file.png"
    get path
    # Missing blob → Active Storage 404, not the theme errors#not_found page.
    assert_response :not_found
    assert_no_match(/class="error404"/, response.body)
  end

  test "social share image is preferred over featured image for open graph" do
    featured = tiny_jpeg_upload(filename: "featured.jpg")
    social = tiny_jpeg_upload(filename: "social.jpg")

    post admin_posts_url, params: {
      post: {
        title: "Share Image Post",
        slug: "share-image-post",
        body: "Hello",
        status: "published",
        published_at: Time.current.iso8601,
        featured_image: featured,
        social_image: social
      }
    }

    created = Post.find_by!(slug: "share-image-post")
    assert created.featured_image.attached?
    assert created.social_image.attached?

    get post_path("share-image-post")
    assert_response :success
    og_image = response.body[/<meta property="og:image" content="([^"]+)">/, 1]
    assert_match %r{/rails/active_storage/}, og_image
    assert_includes og_image, "social.jpg"
    assert_not_includes og_image, "featured.jpg"
  end

  test "open graph falls back to featured image when social share image is missing" do
    featured = tiny_jpeg_upload(filename: "featured-only.jpg")

    post admin_posts_url, params: {
      post: {
        title: "Featured Only",
        slug: "featured-only",
        body: "Hello",
        status: "published",
        published_at: Time.current.iso8601,
        featured_image: featured
      }
    }

    created = Post.find_by!(slug: "featured-only")
    assert created.featured_image.attached?
    assert_not created.social_image.attached?

    get post_path("featured-only")
    assert_response :success
    og_image = response.body[/<meta property="og:image" content="([^"]+)">/, 1]
    assert_includes og_image, "featured-only.jpg"
  end

  test "effective_og_image_url prefers social_image over featured_image" do
    post = Post.create!(
      title: "Prefer Social",
      slug: "prefer-social",
      body: "x",
      status: "published",
      published_at: Time.current
    )
    post.featured_image.attach(io: StringIO.new(minimal_jpeg_bytes), filename: "f.jpg", content_type: "image/jpeg")
    post.social_image.attach(io: StringIO.new(minimal_jpeg_bytes), filename: "s.jpg", content_type: "image/jpeg")

    url = post.effective_og_image_url(view_context_stub)
    assert_includes url, post.social_image.blob.key
  end

  private

  def view_context_stub
    Class.new {
      include Rails.application.routes.url_helpers

      def default_url_options
        { host: "www.example.com" }
      end

      def rails_blob_url(attachment, **_opts)
        "https://www.example.com/rails/active_storage/blobs/#{attachment.blob.key}"
      end
    }.new
  end

  def tiny_jpeg_upload(filename: "test-upload.jpg")
    path = Rails.root.join("tmp", filename)
    FileUtils.mkdir_p(path.dirname)
    File.binwrite(path, minimal_jpeg_bytes)
    Rack::Test::UploadedFile.new(path, "image/jpeg", true)
  end

  def minimal_jpeg_bytes
    Base64.decode64(
      "/9j/4AAQSkZJRgABAQAAAQABAAD/2wCEAAkGBxAQEBUQEBAVFhUVFRUVFRUVFRUWFxUXFhUYHSggGBolGxUVITEhJSkrLi4uFx8zODMtNygtLisBCgoKDg0OGxAQGy0lHyUtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLf/AABEIAAEAAQMBIgACEQEDEQH/xAAbAAACAwEBAQAAAAAAAAAAAAADBAECBQYAB//EADkQAAIBAgQDBgQGAwAAAAAAAAECAwQRAAUSITFBBhMiUWEycYGRQrHBFCNSYnKh0fAVFjOS/8QAGQEAAwEBAQAAAAAAAAAAAAAAAQIDAAQF/8QAIhEAAgICAgMBAQEAAAAAAAAAAAECEQMhEjFBBFEiYZEy/9oADAMBAAIRAxEAPwDlwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAH/2Q=="
    )
  end
end
