require "test_helper"

class Themes::SummaryTest < ActiveSupport::TestCase
  test "returns original HTML when under the word limit" do
    html = "<p>Short one.</p><p>Short two.</p>"

    result = Themes::Summary.call(html, word_limit: 50)

    assert_equal false, result.has_more
    assert_includes result.html, "<p>Short one.</p>"
    assert_includes result.html, "<p>Short two.</p>"
  end

  test "preserves paragraph structure in truncated excerpts" do
    html = <<~HTML.gsub(/\n/, "")
      <p>First paragraph stays intact with enough words here already.</p>
      <p>Second paragraph continues the story with more words for the cut.</p>
      <p>Third paragraph should often be omitted once the limit is hit.</p>
    HTML

    result = Themes::Summary.call(html, word_limit: 12)

    assert_equal true, result.has_more
    assert_includes result.html, "<p>First paragraph stays intact with enough words here already.</p>"
    assert_match %r{<p>Second paragraph}, result.html
    assert_no_match %r{Third paragraph}, result.html
    refute_match %r{\A<p>[^<]+</p>\z}, result.html.strip
  end

  test "preserves br line breaks inside truncated excerpts" do
    html = "<p>Line one starts here.<br>Line two keeps going with words.<br>Line three and more words after that for padding past the limit.</p>"

    result = Themes::Summary.call(html, word_limit: 10)

    assert_equal true, result.has_more
    assert_includes result.html, "<br>"
    assert_includes result.html, "Line one"
    assert_includes result.html, "Line two"
  end

  test "rounds up to the end of the current sentence" do
    html = "<p>Alpha beta gamma. Delta epsilon zeta. Eta theta iota.</p>"

    result = Themes::Summary.call(html, word_limit: 4)

    assert_equal true, result.has_more
    assert_includes result.html, "Alpha beta gamma."
    assert_includes result.html, "Delta epsilon zeta."
    assert_no_match %r{Eta theta}, result.html
  end

  test "returns empty result for blank HTML" do
    result = Themes::Summary.call("   ", word_limit: 10)

    assert_equal "", result.html
    assert_equal false, result.has_more
  end
end
