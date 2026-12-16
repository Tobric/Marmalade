require "test_helper"
require "zip"

class Themes::PackageValidatorTest < ActiveSupport::TestCase
  test "accepts a valid theme zip with layout and home" do
    path = build_zip do |zip|
      zip.get_output_stream("theme.json") { |f| f.write({ name: "Demo", api_version: 1 }.to_json) }
      zip.get_output_stream("layout.liquid") { |f| f.write("{{ content_for_layout }}") }
      zip.get_output_stream("home.liquid") { |f| f.write("home") }
      zip.get_output_stream("post.liquid") { |f| f.write("post") }
      zip.get_output_stream("tag.liquid") { |f| f.write("tag") }
      zip.get_output_stream("search.liquid") { |f| f.write("search") }
      zip.get_output_stream("404.liquid") { |f| f.write("404") }
      zip.get_output_stream("assets/theme.css") { |f| f.write("body{}") }
    end

    result = Themes::PackageValidator.call(path)
    assert result.ok?, result.errors.inspect
  ensure
    File.delete(path) if path && File.exist?(path)
  end

  test "rejects ruby and missing layout" do
    path = build_zip do |zip|
      zip.get_output_stream("home.liquid") { |f| f.write("home") }
      zip.get_output_stream("evil.rb") { |f| f.write("puts 1") }
    end

    result = Themes::PackageValidator.call(path)
    assert_not result.ok?
    assert_includes result.errors.join(" "), "forbidden file"
    assert_includes result.errors.join(" "), "missing layout.liquid"
  ensure
    File.delete(path) if path && File.exist?(path)
  end

  test "rejects path traversal entries" do
    path = build_zip do |zip|
      zip.get_output_stream("layout.liquid") { |f| f.write("x") }
      zip.get_output_stream("home.liquid") { |f| f.write("x") }
      zip.get_output_stream("../outside.css") { |f| f.write("x") }
    end

    result = Themes::PackageValidator.call(path)
    assert_not result.ok?
    assert_includes result.errors.join(" "), "illegal path"
  ensure
    File.delete(path) if path && File.exist?(path)
  end

  private

  def build_zip
    file = Tempfile.new([ "theme", ".zip" ])
    file.close
    Zip::File.open(file.path, create: true) do |zip|
      yield zip
    end
    file.path
  end
end
