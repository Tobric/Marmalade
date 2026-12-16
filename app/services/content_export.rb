require "zip"

# Builds a zip of all posts as plain markdown plus uploaded files.
# Format is intentionally simple for later re-import:
#   posts/<slug>.md          — "# Title\n\n<body>" (MarkdownUploader-compatible)
#   uploads/<slug>/...       — featured_image, social_image, and images binaries
#   manifest.json            — status, SEO, tags, and file paths
class ContentExport
  VERSION = 1

  def self.call
    new.call
  end

  def call
    buffer = Zip::OutputStream.write_buffer do |zip|
      manifest_posts = []

      Post.newest_first.find_each do |post|
        write_markdown(zip, post)
        files = write_uploads(zip, post)
        manifest_posts << manifest_entry(post, files)
      end

      zip.put_next_entry("manifest.json")
      zip.write JSON.pretty_generate(
        version: VERSION,
        exported_at: Time.current.iso8601,
        posts: manifest_posts
      )
    end

    buffer.rewind
    buffer
  end

  def filename
    "marmalade-export-#{Time.current.utc.strftime("%Y%m%d-%H%M%S")}.zip"
  end

  private

  def write_markdown(zip, post)
    zip.put_next_entry("posts/#{post.slug}.md")
    zip.write "# #{post.title}\n\n#{post.body_markdown.to_s.rstrip}\n"
  end

  def write_uploads(zip, post)
    files = { "featured_image" => nil, "social_image" => nil, "images" => [] }

    if post.featured_image.attached?
      path = "uploads/#{post.slug}/featured_image#{extension_for(post.featured_image)}"
      write_blob(zip, path, post.featured_image)
      files["featured_image"] = path
    end

    if post.social_image.attached?
      path = "uploads/#{post.slug}/social_image#{extension_for(post.social_image)}"
      write_blob(zip, path, post.social_image)
      files["social_image"] = path
    end

    post.images.each_with_index do |image, index|
      path = "uploads/#{post.slug}/images/#{index + 1}-#{safe_filename(image)}"
      write_blob(zip, path, image)
      files["images"] << path
    end

    files
  end

  def write_blob(zip, path, attachment)
    zip.put_next_entry(path)
    zip.write attachment.download
  end

  def manifest_entry(post, files)
    {
      "slug" => post.slug,
      "title" => post.title,
      "status" => post.status,
      "published_at" => post.published_at&.iso8601,
      "seo_title" => post.seo_title,
      "seo_description" => post.seo_description,
      "canonical_url" => post.canonical_url,
      "exclude_from_sitemap" => post.exclude_from_sitemap,
      "tags" => post.tags.order(:name).pluck(:name),
      "markdown" => "posts/#{post.slug}.md",
      "featured_image" => files["featured_image"],
      "featured_image_alt" => post.featured_image_alt.to_s,
      "social_image" => files["social_image"],
      "social_image_alt" => post.social_image_alt.to_s,
      "images" => files["images"],
      "images_alts" => post.images.map { |image| post.alt_for_image(image) }
    }
  end

  def extension_for(attachment)
    ext = File.extname(attachment.filename.to_s)
    ext.presence || ".bin"
  end

  def safe_filename(attachment)
    name = attachment.filename.to_s
    name = "file.bin" if name.blank?
    name.gsub(/[^\w.\-]+/, "_")
  end
end
