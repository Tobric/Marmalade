require "test_helper"

class PostImagesTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @user = users(:one)
    sign_in_as(@user)
    Theme.ensure_bundled!
    SiteSetting.current.update!(name: "Marmalade", active_theme_key: "default")
  end

  test "admin can upload a featured image and liquid renders srcset" do
    skip "libvips/ImageMagick unavailable" unless Images::Variants.processor_available?

    jpeg = tiny_jpeg_upload

    assert_difference -> { Post.count }, 1 do
      post admin_posts_url, params: {
        post: {
          title: "With Image",
          slug: "with-image",
          body_markdown: "Photo post",
          status: "published",
          published_at: Time.current.iso8601,
          featured_image: jpeg
        }
      }
    end

    created = Post.find_by!(slug: "with-image")
    assert created.featured_image.attached?
    assert ActiveStorage::Blob.exists?(created.featured_image.blob_id)

    perform_enqueued_jobs

    get post_path("with-image")
    assert_response :success
    assert_includes response.body, "entry-featured-image"
    assert_includes response.body, 'loading="lazy"'
    assert_match(/srcset="/, response.body)
    assert_match(/480w/, response.body)
  end

  test "jpeg variant options strip metadata and use quality 80" do
    options = Images::Variants.variant_options(800, content_type: "image/jpeg")
    assert_equal [ 800, 3200 ], options[:resize_to_limit]
    assert_equal :jpeg, options[:format]
    assert_equal 80, options[:saver][:quality]
    assert_equal true, options[:saver][:strip]
  end

  test "png variant options keep png format" do
    options = Images::Variants.variant_options(800, content_type: "image/png")
    assert_equal [ 800, 3200 ], options[:resize_to_limit]
    assert_equal :png, options[:format]
    assert_equal true, options[:saver][:strip]
    assert_nil options[:saver][:quality]
  end

  test "admin can upload a png featured image without converting to jpeg" do
    png = tiny_png_upload

    post admin_posts_url, params: {
      post: {
        title: "PNG Post",
        slug: "png-post",
        body_markdown: "PNG",
        status: "published",
        published_at: Time.current.iso8601,
        featured_image: png,
        featured_image_alt: "A PNG diagram"
      }
    }

    created = Post.find_by!(slug: "png-post")
    assert created.featured_image.attached?
    assert_equal "image/png", created.featured_image.content_type
    assert_equal "A PNG diagram", created.featured_image_alt
    assert_match(/\.png\z/i, created.featured_image.filename.to_s)

    get post_path("png-post")
    assert_response :success
    assert_includes response.body, 'alt="A PNG diagram"'
  end

  test "featured image alt defaults to post title when blank" do
    jpeg = tiny_jpeg_upload

    post admin_posts_url, params: {
      post: {
        title: "Alt Fallback",
        slug: "alt-fallback",
        body_markdown: "Hi",
        status: "published",
        published_at: Time.current.iso8601,
        featured_image: jpeg,
        featured_image_alt: ""
      }
    }

    created = Post.find_by!(slug: "alt-fallback")
    assert_equal "", created.featured_image_alt
    assert_equal "Alt Fallback", created.effective_featured_image_alt

    get post_path("alt-fallback")
    assert_response :success
    assert_includes response.body, 'alt="Alt Fallback"'
  end

  test "admin form exposes alt fields and jpeg/png accept" do
    get new_admin_post_url
    assert_response :success
    assert_select "input[name='post[featured_image_alt]']"
    assert_select "input[name='post[social_image_alt]']"
    assert_select "input[type=file][name='post[featured_image]'][accept='image/jpeg,image/png']"
    assert_select "input[type=file][name='post[social_image]'][accept='image/jpeg,image/png']"
    assert_select "input[type=file][name='post[images][]'][accept='image/jpeg,image/png']"
    # Social share image + alt live in Images, not SEO (SEO is title/description/canonical/exclude).
    assert_select "fieldset" do |fieldsets|
      images = fieldsets.find { |fs| fs.to_html.include?("<legend>Images</legend>") }
      seo = fieldsets.find { |fs| fs.to_html.include?("<legend>SEO</legend>") }
      assert images, "expected Images fieldset"
      assert seo, "expected SEO fieldset"
      assert_match(/name="post\[social_image\]"/, images.to_html)
      assert_match(/name="post\[social_image_alt\]"/, images.to_html)
      assert_no_match(/name="post\[social_image\]"/, seo.to_html)
      assert_match(/name="post\[seo_title\]"/, seo.to_html)
      assert_match(/name="post\[seo_description\]"/, seo.to_html)
      assert_match(/name="post\[canonical_url\]"/, seo.to_html)
      assert_match(/name="post\[exclude_from_sitemap\]"/, seo.to_html)
    end
  end

  test "rejects non jpeg/png uploads" do
    path = Rails.root.join("tmp/test-upload.gif")
    FileUtils.mkdir_p(path.dirname)
    File.binwrite(path, "GIF89a")
    gif = Rack::Test::UploadedFile.new(path, "image/gif", true)

    assert_no_difference -> { Post.count } do
      post admin_posts_url, params: {
        post: {
          title: "Bad Image",
          slug: "bad-image",
          body_markdown: "nope",
          status: "draft",
          featured_image: gif
        }
      }
    end
    assert_response :unprocessable_entity
  end

  test "additional image alt persists and appears in liquid" do
    jpeg = tiny_jpeg_upload(filename: "extra.jpg")

    post admin_posts_url, params: {
      post: {
        title: "Extras",
        slug: "extras",
        body_markdown: "Body",
        status: "published",
        published_at: Time.current.iso8601,
        images: [ jpeg ]
      }
    }
    created = Post.find_by!(slug: "extras")
    assert created.images.attached?
    blob_id = created.images.first.blob_id

    patch admin_post_url(created), params: {
      post: {
        title: "Extras",
        slug: "extras",
        body_markdown: "Body",
        status: "published",
        published_at: created.published_at.to_date.iso8601,
        images_alts: { blob_id.to_s => "Extra chart" }
      }
    }
    assert_redirected_to edit_admin_post_path(created)

    created.reload
    assert_equal "Extra chart", created.alt_for_image(created.images.first)
  end

  private

  def tiny_jpeg_upload(filename: "test-upload.jpg")
    path = Rails.root.join("tmp", filename)
    FileUtils.mkdir_p(path.dirname)

    if Images::Variants.processor_available?
      begin
        require "vips"
        img = Vips::Image.black(64, 48) + 180
        img = img.bandjoin([ img, img ])
        img.write_to_file(path.to_s, Q: 90)
      rescue LoadError, StandardError
        File.binwrite(path, minimal_jpeg_bytes)
      end
    else
      File.binwrite(path, minimal_jpeg_bytes)
    end

    Rack::Test::UploadedFile.new(path, "image/jpeg", true)
  end

  def tiny_png_upload(filename: "test-upload.png")
    path = Rails.root.join("tmp", filename)
    FileUtils.mkdir_p(path.dirname)
    File.binwrite(path, minimal_png_bytes)
    Rack::Test::UploadedFile.new(path, "image/png", true)
  end

  def minimal_jpeg_bytes
    # 1x1 pixel JPEG
    Base64.decode64(
      "/9j/4AAQSkZJRgABAQAAAQABAAD/2wCEAAkGBxAQEBUQEBAVFhUVFRUVFRUVFRUWFxUXFhUYHSggGBolGxUVITEhJSkrLi4uFx8zODMtNygtLisBCgoKDg0OGxAQGy0lHyUtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLf/AABEIAAEAAQMBIgACEQEDEQH/xAAbAAACAwEBAQAAAAAAAAAAAAADBAECBQYAB//EADkQAAIBAgQDBgQGAwAAAAAAAAECAwQRAAUSITFBBhMiUWEycYGRQrHBFCNSYnKh0fAVFjOS/8QAGQEAAwEBAQAAAAAAAAAAAAAAAQIDAAQF/8QAIhEAAgICAgMBAQEAAAAAAAAAAAECEQMhEjFBBFEiYZEy/9oADAMBAAIRAxEAPwDlwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAH/2Q=="
    )
  end

  def minimal_png_bytes
    # 1x1 transparent PNG
    Base64.decode64(
      "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
    )
  end
end
