require "test_helper"
require "stringio"

class MarkdownUploaderTest < ActiveSupport::TestCase
  test "rejects files containing YAML frontmatter" do
    io = StringIO.new("---\ntitle: Hi\n---\n\n# Body\n")

    error = assert_raises(MarkdownUploader::FrontmatterError) do
      MarkdownUploader.import!(io: io, filename: "hi.md")
    end
    assert_match(/frontmatter/i, error.message)
  end

  test "detects frontmatter with BOM and closing dots" do
    content = "\uFEFF---\nslug: x\n...\n\nHello"
    assert MarkdownUploader.contains_frontmatter?(content)
  end

  test "imports plain markdown and creates a draft post" do
    io = StringIO.new("# Hello World\n\nSome **text**.\n")
    post = MarkdownUploader.import!(io: io, filename: "hello-world.md")

    assert_equal "Hello World", post.title
    assert_equal "hello-world", post.slug
    assert_equal "draft", post.status
    assert_includes post.body_html, "<strong>text</strong>"
    assert_not_includes post.body_markdown, "# Hello World"
  end

  test "re-upload overwrites an existing post by slug" do
    existing = Post.create!(title: "Old", slug: "note", body_markdown: "old", status: "draft")
    io = StringIO.new("# Note\n\nNew body.\n")
    post = MarkdownUploader.import!(io: io, filename: "note.md")

    assert_equal existing.id, post.id
    assert_equal "Note", post.title
    assert_includes post.body_markdown, "New body"
  end
end
