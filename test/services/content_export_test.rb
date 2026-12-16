require "test_helper"
require "zip"

class ContentExportTest < ActiveSupport::TestCase
  setup do
    @post = Post.create!(
      title: "Export Sample",
      slug: "export-sample",
      body_markdown: "Body with **markdown**.",
      status: "published",
      published_at: Time.current,
      seo_title: "SEO Export",
      seo_description: "Desc"
    )
    tag = Tag.create!(name: "News", slug: "news")
    @post.tags << tag

    jpeg = Base64.decode64(
      "/9j/4AAQSkZJRgABAQAAAQABAAD/2wCEAAkGBxAQEBUQEBAVFhUVFRUVFRUVFRUWFxUXFhUYHSggGBolGxUVITEhJSkrLi4uFx8zODMtNygtLisBCgoKDg0OGxAQGy0lHyUtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLf/AABEIAAEAAQMBIgACEQEDEQH/xAAbAAACAwEBAQAAAAAAAAAAAAADBAECBQYAB//EADkQAAIBAgQDBgQGAwAAAAAAAAECAwQRAAUSITFBBhMiUWEycYGRQrHBFCNSYnKh0fAVFjOS/8QAGQEAAwEBAQAAAAAAAAAAAAAAAQIDAAQF/8QAIhEAAgICAgMBAQEAAAAAAAAAAAECEQMhEjFBBFEiYZEy/9oADAMBAAIRAxEAPwDlwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAH/2Q=="
    )
    @post.featured_image.attach(
      io: StringIO.new(jpeg),
      filename: "hero.jpg",
      content_type: "image/jpeg"
    )
  end

  test "builds zip with markdown uploads and manifest" do
    buffer = ContentExport.call
    entries = {}

    Zip::InputStream.open(buffer) do |zip|
      while (entry = zip.get_next_entry)
        entries[entry.name] = zip.read
      end
    end

    assert entries.key?("posts/export-sample.md")
    assert_equal "# Export Sample\n\nBody with **markdown**.\n", entries["posts/export-sample.md"]

    featured = entries.keys.find { |name| name.start_with?("uploads/export-sample/featured_image") }
    assert featured, "expected featured image in zip"
    assert entries[featured].bytesize.positive?

    manifest = JSON.parse(entries.fetch("manifest.json"))
    assert_equal 1, manifest["version"]
    post_meta = manifest["posts"].find { |row| row["slug"] == "export-sample" }
    assert_equal "published", post_meta["status"]
    assert_equal "SEO Export", post_meta["seo_title"]
    assert_equal [ "News" ], post_meta["tags"]
    assert_equal "posts/export-sample.md", post_meta["markdown"]
    assert_equal featured, post_meta["featured_image"]

    # Markdown stays importable without frontmatter.
    assert_not MarkdownUploader.contains_frontmatter?(entries["posts/export-sample.md"])
    imported = MarkdownUploader.import!(
      io: StringIO.new(entries["posts/export-sample.md"]),
      filename: "export-sample.md",
      overwrite: false
    )
    assert_equal "Export Sample", imported.title
    assert_includes imported.body_markdown, "Body with **markdown**."
  end
end
