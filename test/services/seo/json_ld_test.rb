require "test_helper"
require "ostruct"

class Seo::JsonLdTest < ActiveSupport::TestCase
  setup do
    @settings = SiteSetting.current
    @settings.update!(
      name: "Marmalade",
      description: "A quiet place.",
      schema_entity_type: "Person",
      author_name: "Ada Example",
      author_url: "https://example.com/about",
      author_same_as: "https://x.com/ada\nhttps://github.com/ada"
    )
    @view = Class.new {
      include Rails.application.routes.url_helpers
      def default_url_options
        { host: "www.example.com" }
      end
      def request
        OpenStruct.new(original_url: "http://www.example.com/")
      end
    }.new
  end

  test "home graph includes website person and profile page" do
    doc = Seo::JsonLd.new(
      settings: @settings,
      view: @view,
      page: {
        title: "Home",
        meta_description: "A quiet place.",
        canonical_url: "http://www.example.com/",
        schema_type: "ProfilePage",
        is_home: true
      }
    ).document

    types = doc["@graph"].map { |n| n["@type"] }
    assert_includes types, "WebSite"
    assert_includes types, "Person"
    assert_includes types, "ProfilePage"

    person = doc["@graph"].find { |n| n["@type"] == "Person" }
    assert_equal "Ada Example", person["name"]
    assert_equal "https://example.com/about", person["url"]
    assert_equal [ "https://x.com/ada", "https://github.com/ada" ], person["sameAs"]

    page = doc["@graph"].find { |n| n["@type"] == "ProfilePage" }
    assert_equal({ "@id" => person["@id"] }, page["mainEntity"])
  end

  test "organization entity uses organization type and single website homepage" do
    @settings.update!(schema_entity_type: "Organization", author_name: "Marmalade Co")
    doc = Seo::JsonLd.new(
      settings: @settings,
      view: @view,
      page: {
        title: "Home",
        canonical_url: "http://www.example.com/",
        schema_type: "WebSite",
        is_home: true
      }
    ).document

    websites = doc["@graph"].select { |n| n["@type"] == "WebSite" }
    assert_equal 1, websites.size
    assert websites.first["mainEntity"].present?
    assert doc["@graph"].any? { |n| n["@type"] == "Organization" && n["name"] == "Marmalade Co" }
  end

  test "article page includes article node with author" do
    post = Post.create!(
      title: "Hello",
      slug: "hello",
      body: "Body",
      status: "published",
      published_at: Time.utc(2026, 1, 2, 12),
      seo_description: "About hello"
    )

    doc = Seo::JsonLd.new(
      settings: @settings,
      view: @view,
      page: {
        title: "Hello — Marmalade",
        meta_description: "About hello",
        canonical_url: "http://www.example.com/hello",
        schema_type: "Article",
        is_post: true
      },
      post: post
    ).document

    article = doc["@graph"].find { |n| n["@type"] == "Article" }
    assert_equal "Hello", article["headline"]
    assert_equal "About hello", article["description"]
    assert_equal({ "@id" => "#{@view.root_url}#person" }, article["author"])
  end

  test "to_json escapes script breakouts" do
    @settings.update!(author_name: "</script><script>alert(1)")
    json = Seo::JsonLd.new(
      settings: @settings,
      view: @view,
      page: { title: "Home", canonical_url: "http://www.example.com/", is_home: true, schema_type: "ProfilePage" }
    ).to_json

    assert_includes json, '\u003c'
    assert_not_includes json, "</script>"
  end
end
