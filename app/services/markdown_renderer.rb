require "kramdown"
require "kramdown-parser-gfm"
require "sanitize"

# Renders markdown to HTML and sanitises the result for safe storage/display.
class MarkdownRenderer
  ALLOWED_ELEMENTS = %w[
    a abbr b blockquote br code del div em h1 h2 h3 h4 h5 h6 hr i img kbd
    li mark ol p pre q s samp small span strong sub sup table tbody td tfoot
    th thead tr u ul
  ].freeze

  ALLOWED_ATTRIBUTES = {
    "a" => %w[href title],
    "img" => %w[src alt title width height],
    "code" => %w[class],
    "pre" => %w[class],
    "div" => %w[class],
    "span" => %w[class],
    "td" => %w[align],
    "th" => %w[align]
  }.freeze

  def self.render(markdown)
    new.render(markdown)
  end

  def render(markdown)
    return "" if markdown.blank?

    html = Kramdown::Document.new(markdown.to_s, input: "GFM", hard_wrap: false).to_html
    Sanitize.fragment(
      html,
      elements: ALLOWED_ELEMENTS,
      attributes: ALLOWED_ATTRIBUTES,
      protocols: {
        "a" => { "href" => %w[http https mailto] },
        "img" => { "src" => %w[http https] }
      }
    )
  end
end
