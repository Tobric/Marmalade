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
          body: "Photo post",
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
        body: "PNG",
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
        body: "Hi",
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

  test "admin form hides alt until image exists and keeps jpeg/png accept" do
    get new_admin_post_url
    assert_response :success
    assert_select "input[type=file][name='post[featured_image]'][accept='image/jpeg,image/png']"
    assert_select "input[type=file][name='post[social_image]'][accept='image/jpeg,image/png']"
    assert_select "input[type=file][name='post[images][]']", count: 0
    assert_select "lexxy-editor[data-controller~='lexxy-image-alt']"
    # Alt controls exist for JS reveal but stay hidden with no uploaded image.
    assert_select ".image-slot-alt[hidden] input[name='post[featured_image_alt]']"
    assert_select ".image-slot-alt[hidden] input[name='post[social_image_alt]']"
    assert_select "input[name='post[featured_image_alt]'][placeholder='']"
    assert_select "input[name='post[social_image_alt]'][placeholder='']"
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

  test "edit form shows alt under attached featured and social images" do
    post_record = Post.create!(
      title: "With Images",
      slug: "with-images",
      body: "<p>Hi</p>",
      status: "draft",
      featured_image_alt: "",
      social_image_alt: ""
    )
    bytes = minimal_jpeg_bytes
    post_record.featured_image.attach(io: StringIO.new(bytes), filename: "feat.jpg", content_type: "image/jpeg")
    post_record.social_image.attach(io: StringIO.new(bytes), filename: "soc.jpg", content_type: "image/jpeg")

    get edit_admin_post_url(post_record)
    assert_response :success
    assert_select ".image-slot-alt:not([hidden]) input[name='post[featured_image_alt]']"
    assert_select ".image-slot-alt:not([hidden]) input[name='post[social_image_alt]']"
    assert_select "label", text: "Alt text for featured image"
    assert_select "label", text: "Alt text for social share image"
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
          body: "nope",
          status: "draft",
          featured_image: gif
        }
      }
    end
    assert_response :unprocessable_entity
  end

  test "inline ActionText image with alt and caption renders on the public post" do
    path = Rails.root.join("tmp/inline-public.jpg")
    FileUtils.mkdir_p(path.dirname)
    File.binwrite(path, minimal_jpeg_bytes)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: File.open(path),
      filename: "inline-public.jpg",
      content_type: "image/jpeg"
    )

    html = <<~HTML
      <div>
        <p>Before image.</p>
        <action-text-attachment
          sgid="#{blob.attachable_sgid}"
          content-type="image/jpeg"
          url="#{rails_blob_path(blob, only_path: true)}"
          filename="inline-public.jpg"
          filesize="#{blob.byte_size}"
          width="1"
          height="1"
          previewable="true"
          presentation="gallery"
          alt="A sunlit desk"
          caption="Morning light"></action-text-attachment>
        <p>After image.</p>
      </div>
    HTML

    post_record = Post.create!(
      title: "Inline Public",
      slug: "inline-public",
      body: html,
      status: "published",
      published_at: 1.minute.ago
    )

    assert_includes post_record.body.body.to_html, 'alt="A sunlit desk"'
    assert_includes post_record.body.body.to_html, 'caption="Morning light"'
    assert_includes ActionText::Attachment::ATTRIBUTES, "alt"

    get post_path(post_record.slug)
    assert_response :success
    assert_includes response.body, "Before image."
    assert_includes response.body, 'alt="A sunlit desk"'
    assert_includes response.body, "Morning light"
    assert_match(/<img[^>]+alt="A sunlit desk"/, response.body)
    assert_select ".entry-content figure.attachment img"
  end

  test "title-only update skips image variant processing" do
    bytes = minimal_jpeg_bytes
    post_record = Post.create!(title: "Skip Process", slug: "skip-process", body: "<p>Hi</p>", status: "draft")
    post_record.featured_image.attach(io: StringIO.new(bytes), filename: "feat.jpg", content_type: "image/jpeg")
    post_record.social_image.attach(io: StringIO.new(bytes), filename: "soc.jpg", content_type: "image/jpeg")

    assert_no_enqueued_jobs only: VariantsProcessJob do
      patch admin_post_url(post_record), params: {
        post: {
          title: "Skip Process Edited",
          slug: "skip-process",
          body: "<p>Hi</p>",
          status: "draft"
        }
      }
    end

    assert_redirected_to edit_admin_post_path(post_record)
    post_record.reload
    assert post_record.featured_image.attached?
    assert post_record.social_image.attached?
  end

  test "attaching a new featured image enqueues variant processing once" do
    jpeg = tiny_jpeg_upload(filename: "new-feat.jpg")
    post_record = Post.create!(title: "New Feat", slug: "new-feat", body: "<p>Hi</p>", status: "draft")

    assert_enqueued_jobs 1, only: VariantsProcessJob do
      patch admin_post_url(post_record), params: {
        post: {
          title: "New Feat",
          slug: "new-feat",
          body: "<p>Hi</p>",
          status: "draft",
          featured_image: jpeg
        }
      }
    end

    assert_redirected_to edit_admin_post_path(post_record)
    assert post_record.reload.featured_image.attached?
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
