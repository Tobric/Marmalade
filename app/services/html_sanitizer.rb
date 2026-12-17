require "sanitize"

# Shared allow-list for theme rich_text settings and legacy markdown HTML.
module HtmlSanitizer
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

  PROTOCOLS = {
    "a" => { "href" => %w[http https mailto] },
    "img" => { "src" => %w[http https] }
  }.freeze

  def self.fragment(html)
    return "" if html.blank?

    Sanitize.fragment(
      html.to_s,
      elements: ALLOWED_ELEMENTS,
      attributes: ALLOWED_ATTRIBUTES,
      protocols: PROTOCOLS
    )
  end
end
