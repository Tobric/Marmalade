require "test_helper"

class SeoJsonLdTest < ActionDispatch::IntegrationTest
  setup do
    @settings = SiteSetting.current
    @settings.update!(
      name: "Marmalade Test",
      description: "A test blog",
      schema_entity_type: "Person",
      author_name: "Ada",
      author_url: "https://example.com/ada",
      author_same_as: "https://x.com/ada",
      sitemap_enabled: true
    )
    Theme.ensure_bundled!

    @post = Post.create!(
      title: "Visible Post",
      slug: "visible-post",
      body: "Hello **world**",
      status: "published",
      published_at: Time.current,
      seo_title: "SEO Visible",
      seo_description: "A social share description"
    )
  end

  test "home includes json-ld twitter cards and no microdata" do
    get root_path
    assert_response :success
    body = response.body

    assert_includes body, 'type="application/ld+json"'
    assert_includes body, '"@graph"'
    assert_includes body, '"@type":"Person"'
    assert_includes body, '"@type":"ProfilePage"'
    assert_includes body, '"name":"Ada"'
    assert_includes body, 'name="twitter:card"'
    assert_includes body, 'name="twitter:title"'
    assert_includes body, 'name="twitter:description"'
    assert_not_includes body, "itemscope"
    assert_not_includes body, "itemprop="
    assert_not_includes body, "itemtype="
  end

  test "organization schema uses website homepage type" do
    @settings.update!(schema_entity_type: "Organization", author_name: "Marmalade Org")
    get root_path
    assert_response :success
    assert_includes response.body, '"@type":"Organization"'
    assert_includes response.body, '"@type":"WebSite"'
    assert_includes response.body, '"name":"Marmalade Org"'
  end

  test "post includes article json-ld and twitter image card fields" do
    get post_path("visible-post")
    assert_response :success
    body = response.body

    assert_includes body, '"@type":"Article"'
    assert_includes body, '"headline":"SEO Visible"'
    assert_includes body, 'name="twitter:card"'
    assert_includes body, 'name="twitter:title" content="SEO Visible"'
    assert_includes body, 'name="twitter:description" content="A social share description"'
    assert_not_includes body, "itemscope"
  end

  test "search pages are noindex follow" do
    get search_path(q: "hello")
    assert_response :success
    assert_includes response.body, 'name="robots" content="noindex,follow"'
  end

  test "admin can save schema entity and author profile" do
    user = users(:one)
    sign_in_as(user)

    patch admin_settings_path, params: {
      section: "seo",
      site_setting: {
        schema_entity_type: "Organization",
        author_name: "Org Name",
        author_url: "https://example.com/org",
        author_same_as: "https://linkedin.com/company/org",
        title: @settings.title,
        meta_description: @settings.meta_description,
        site_url: @settings.site_url,
        sitemap_enabled: @settings.sitemap_enabled
      }
    }

    assert_response :redirect
    @settings.reload
    assert_equal "Organization", @settings.schema_entity_type
    assert_equal "Org Name", @settings.author_name
    assert_equal "https://example.com/org", @settings.author_url
    assert_equal [ "https://linkedin.com/company/org" ], @settings.author_same_as_urls
  end

  test "SEO settings form exposes schema and author fields" do
    user = users(:one)
    sign_in_as(user)
    get admin_settings_path
    assert_response :success
    body = response.body
    assert_match(/name="site_setting\[schema_entity_type\]"/, body)
    assert_match(/name="site_setting\[author_name\]"/, body)
    assert_match(/name="site_setting\[author_url\]"/, body)
    assert_match(/name="site_setting\[author_same_as\]"/, body)
    assert_match(/Schema entity/, body)
    assert_match(/Author profile/, body)
  end
end
