require "kramdown"
require "kramdown-parser-gfm"

# Renders markdown to HTML and sanitises the result for safe storage/display.
# Kept for historical migrations and any legacy theme.json `markdown` values
# that still need a one-shot conversion; public Liquid paths use rich_text + HtmlSanitizer.
class MarkdownRenderer
  ALLOWED_ELEMENTS = HtmlSanitizer::ALLOWED_ELEMENTS
  ALLOWED_ATTRIBUTES = HtmlSanitizer::ALLOWED_ATTRIBUTES

  def self.render(markdown)
    new.render(markdown)
  end

  def render(markdown)
    return "" if markdown.blank?

    html = Kramdown::Document.new(markdown.to_s, input: "GFM", hard_wrap: false).to_html
    HtmlSanitizer.fragment(html)
  end
end
