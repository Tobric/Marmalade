module Themes
  # Sentence-rounded excerpt from rendered HTML.
  # Cuts inside the HTML tree so paragraph / heading structure and line breaks are preserved.
  class Summary
    Result = Struct.new(:html, :has_more, keyword_init: true)
    SENTENCE_END = /[.!?]["')\]\}]*?(?=\s|\z)/
    HEADING_TAGS = %w[h1 h2 h3 h4 h5 h6].freeze

    def self.call(html, word_limit: 150)
      new(html, word_limit: word_limit).call
    end

    def initialize(html, word_limit: 150)
      @html = html.to_s
      @word_limit = [ word_limit.to_i, 1 ].max
    end

    def call
      text = plain_text(@html)
      return Result.new(html: "", has_more: false) if text.blank?

      words = text.split(/\s+/)
      return Result.new(html: @html, has_more: false) if words.size <= @word_limit

      cut = sentence_cut_position(@html, @word_limit)
      remainder = plain_text(@html[cut..] || "")
      if remainder.blank?
        return Result.new(html: @html.strip, has_more: false)
      end

      excerpt = balance_tags(@html[0...cut])
      Result.new(html: excerpt.strip, has_more: true)
    end

    private

    def plain_text(html)
      ActionController::Base.helpers.strip_tags(html).gsub(/\s+/, " ").strip
    end

    def balance_tags(html)
      Nokogiri::HTML::DocumentFragment.parse(html).to_html
    end

    def sentence_cut_position(html, word_limit)
      word_count = 0
      fallback_cut = html.length
      fallback_context = :other
      last_paragraph_sentence = 0
      looking_for_sentence_end = false
      context_stack = []

      scan_html_tokens(html) do |part, html_offset|
        if part.start_with?("<")
          update_context_stack!(context_stack, part)
          next
        end

        current_context = text_context(context_stack)

        if current_context == :paragraph
          part.scan(SENTENCE_END) do
            last_paragraph_sentence = html_offset + Regexp.last_match.end(0)
          end
        end

        if looking_for_sentence_end
          if (match = SENTENCE_END.match(part))
            if current_context == :heading && last_paragraph_sentence.positive?
              return last_paragraph_sentence
            end
            return html_offset + match.end(0)
          end
          next
        end

        part.scan(/\S+/) do
          word_count += 1
          next if word_count < word_limit

          search_from = Regexp.last_match.begin(0)
          fallback_cut = html_offset + Regexp.last_match.end(0)
          fallback_context = current_context
          looking_for_sentence_end = true

          if (match = SENTENCE_END.match(part, search_from))
            if current_context == :heading && last_paragraph_sentence.positive?
              return last_paragraph_sentence
            end
            return html_offset + match.end(0)
          end

          break
        end
      end

      if fallback_context == :heading && last_paragraph_sentence.positive?
        return last_paragraph_sentence
      end

      fallback_cut
    end

    def scan_html_tokens(html)
      offset = 0
      html.scan(/<[^>]*>|[^<]+/m) do |part|
        yield part, offset
        offset += part.length
      end
    end

    def update_context_stack!(stack, tag)
      if (closing = tag.match(/\A<\s*\/\s*(p|h[1-6])\b/i))
        name = closing[1].downcase
        idx = stack.rindex(name)
        stack.delete_at(idx) if idx
      elsif (opening = tag.match(/\A<\s*(p|h[1-6])\b/i)) && !tag.match?(/\/\s*>\z/)
        stack << opening[1].downcase
      end
    end

    def text_context(stack)
      stack.reverse_each do |tag|
        return :heading if HEADING_TAGS.include?(tag)
        return :paragraph if tag == "p"
      end
      :other
    end
  end
end
