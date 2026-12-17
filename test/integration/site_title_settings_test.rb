require "test_helper"

class SiteTitleSettingsTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as(@user)
    @settings = SiteSetting.current
    @settings.update!(
      name: "Brand Site",
      title: "",
      description: "Brand tagline",
      meta_description: "",
      active_theme_key: "default"
    )
    Theme.ensure_bundled!
  end

  test "SEO form includes homepage title and meta description" do
    get admin_settings_path
    assert_response :success
    body = response.body
    assert_match(/id="seo"/, body)
    assert_match(/name="site_setting\[site_url\]"/, body)
    assert_match(/name="site_setting\[title\]"/, body)
    assert_match(/name="site_setting\[meta_description\]"/, body)
    assert_match(/Site URL/, body)
    assert_match(/Homepage title/, body)
    assert_match(/Homepage meta description/, body)
  end

  test "admin can save site_url" do
    patch admin_settings_path, params: {
      section: "seo",
      site_setting: {
        name: "Brand Site",
        site_url: "https://example.com",
        active_theme_key: @settings.active_theme_key
      }
    }

    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url
    assert_equal "https://example.com", @settings.reload.site_url
  end

  test "admin can save homepage title and meta description" do
    patch admin_settings_path, params: {
      section: "seo",
      site_setting: {
        name: "Brand Site",
        title: "Document Title",
        meta_description: "Home meta blurb",
        active_theme_key: @settings.active_theme_key
      }
    }

    assert_response :redirect; assert_match %r{\Ahttp://www.example.com/admin/settings(?:#.*)?\z}, @response.redirect_url
    @settings.reload
    assert_equal "Document Title", @settings.title
    assert_equal "Home meta blurb", @settings.meta_description
  end

  test "home document title uses site title when set" do
    @settings.update!(title: "Docs Title")
    get root_path
    assert_response :success
    assert_match(%r{<title>Docs Title</title>}, response.body)
    assert_includes response.body, "Brand Site"
  end

  test "home document title falls back to site name" do
    get root_path
    assert_response :success
    assert_match(%r{<title>Brand Site</title>}, response.body)
  end

  test "home meta description uses setting then tagline" do
    get root_path
    assert_response :success
    assert_match(%r{<meta name="description" content="Brand tagline"}, response.body)

    @settings.update!(meta_description: "Custom home meta")
    get root_path
    assert_response :success
    assert_match(%r{<meta name="description" content="Custom home meta"}, response.body)
  end

  test "post document title uses SEO or post title with site name" do
    post = Post.create!(
      title: "A Post",
      slug: "a-post",
      body: "Body",
      status: "published",
      published_at: Time.current,
      seo_title: ""
    )

    @settings.update!(title: "Docs Title")
    get post_path(post.slug)
    assert_response :success
    assert_match(%r{<title>A Post — Brand Site</title>}, response.body)

    post.update!(seo_title: "SEO Title")
    get post_path(post.slug)
    assert_response :success
    assert_match(%r{<title>SEO Title — Brand Site</title>}, response.body)
  end

  test "blank site title does not affect post document title suffix" do
    post = Post.create!(
      title: "Plain",
      slug: "plain",
      body: "Body",
      status: "published",
      published_at: Time.current
    )

    get post_path(post.slug)
    assert_response :success
    assert_match(%r{<title>Plain — Brand Site</title>}, response.body)
  end
end
