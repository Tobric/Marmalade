require "test_helper"

class SiteSettingSeoSchemaTest < ActiveSupport::TestCase
  setup do
    @settings = SiteSetting.current
    @settings.update!(name: "Brand", schema_entity_type: "Person", author_name: "", author_url: "", author_same_as: "")
  end

  test "homepage_schema_type follows entity type" do
    assert_equal "ProfilePage", @settings.homepage_schema_type
    @settings.update!(schema_entity_type: "Organization")
    assert_equal "WebSite", @settings.homepage_schema_type
  end

  test "effective_author_name falls back to site name" do
    assert_equal "Brand", @settings.effective_author_name
    @settings.update!(author_name: "Ada")
    assert_equal "Ada", @settings.effective_author_name
  end

  test "author_same_as_urls splits lines and commas" do
    @settings.update!(author_same_as: "https://a.example\nhttps://b.example, https://c.example")
    assert_equal %w[https://a.example https://b.example https://c.example], @settings.author_same_as_urls
  end

  test "rejects invalid schema entity type" do
    @settings.validation_section = "seo"
    @settings.schema_entity_type = "Widget"
    assert_not @settings.valid?
    assert_includes @settings.errors[:schema_entity_type], "is not included in the list"
  end

  test "rejects invalid author_url" do
    @settings.validation_section = "seo"
    @settings.author_url = "not-a-url"
    assert_not @settings.valid?
    assert_includes @settings.errors[:author_url].join, "absolute"
  end
end
