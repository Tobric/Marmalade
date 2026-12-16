# Helpers for plain markdown import/export. Rejects YAML frontmatter.
# Admin no longer auto-creates posts from upload; the form loads .md into EasyMDE only.
# `import!` remains for export round-trip tests and optional tooling.
class MarkdownUploader
  class FrontmatterError < StandardError; end
  class BlankError < StandardError; end

  # YAML frontmatter: opening --- on line 1, closing --- or ... later.
  # Keep in sync with app/javascript/markdown_editor.js FRONTMATTER_PATTERN.
  FRONTMATTER = /\A\uFEFF?[ \t]*---[ \t]*\r?\n(?:.*\r?\n)*?(?:---|\.\.\.)[ \t]*(?:\r?\n|\z)/m

  def self.import!(io:, filename:, overwrite: true)
    new(io: io, filename: filename, overwrite: overwrite).import!
  end

  def self.contains_frontmatter?(content)
    content.to_s.match?(FRONTMATTER)
  end

  def initialize(io:, filename:, overwrite: true)
    @io = io
    @filename = filename.to_s
    @overwrite = overwrite
  end

  def import!
    content = read_content
    raise FrontmatterError, "Markdown files must not contain YAML frontmatter" if self.class.contains_frontmatter?(content)
    raise BlankError, "Markdown file is empty" if content.strip.empty?

    title = extract_title(content)
    body = strip_leading_title(content, title)
    slug_source = File.basename(@filename, ".*")
    slug_source = title if slug_source.blank? || slug_source == "untitled"

    post = Post.find_by(slug: Post.normalize_slug(slug_source)) if @overwrite
    post ||= Post.new

    if post.new_record?
      post.slug = Post.unique_slug_from(slug_source)
      post.status = "draft"
    end

    post.title = title
    post.body_markdown = body
    post.save!
    post
  end

  private

  def read_content
    data = @io.respond_to?(:read) ? @io.read : @io.to_s
    data = data.force_encoding(Encoding::UTF_8) if data.respond_to?(:force_encoding)
    data.to_s
  end

  def extract_title(content)
    if (match = content.match(/\A\s*#\s+(.+?)\s*$/))
      match[1].strip
    else
      File.basename(@filename, ".*").tr("-_", " ").strip.presence || "Untitled"
    end
  end

  def strip_leading_title(content, title)
    content.sub(/\A\s*#\s+#{Regexp.escape(title)}\s*\r?\n?/, "")
  end
end
