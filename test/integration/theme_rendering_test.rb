require "test_helper"

class ThemeRenderingTest < ActionDispatch::IntegrationTest
  setup do
    Theme.ensure_bundled!
    SiteSetting.current.update!(
      name: "Ada Example",
      description: "Notes and essays",
      active_theme_key: "default"
    )
    Theme.active.update_settings!("sidebar" => "About the author.")
  end

  test "home renders default theme with post summaries" do
    Post.create!(
      title: "First Light",
      slug: "first-light",
      body: "A short post about mornings and coffee.",
      status: "published",
      published_at: Time.current
    )

    get root_path
    assert_response :success
    assert_includes response.body, "Ada Example"
    assert_includes response.body, "First Light"
    assert_includes response.body, "id=\"header\""
    assert_match %r{/theme-assets/theme\.css\?v=\d+}, response.body
  end

  test "conditional get returns 304 without re-rendering liquid body" do
    Post.create!(
      title: "Cacheable",
      slug: "cacheable",
      body: "<p>Body for etag coverage.</p>",
      status: "published",
      published_at: Time.current
    )

    get root_path
    assert_response :success
    etag = response.headers["ETag"]
    assert etag.present?

    get root_path, headers: { "If-None-Match" => etag }
    assert_response :not_modified
    assert_equal "", response.body
  end


  test "theme javascript and css assets are served" do
    get "/theme-assets/theme.css"
    assert_response :success
    assert_includes response.body, ".sidebar-about-cue"
    assert_match %r{\Atext/css}, response.media_type

    get "/theme-assets/theme.js"
    assert_response :success
    assert_includes response.body, "data-sidebar-about-cue"
    assert_includes response.body, "collapseAboutCue"
    assert_includes response.body, "addEventListener('wheel'"
    assert_includes response.body, "turbo:before-cache"
    assert_includes response.body, "turbo:before-render"
    assert_includes response.body, "mobile-sidebar-open"
    assert_match %r{\A(text|application)/javascript}, response.media_type

    get "/theme-assets/infinite-scroll.js"
    assert_response :success
    assert_includes response.body, "turbo:before-cache"
    assert_includes response.body, "data-infinite-scroll-appended"
    assert_includes response.body, "turbo:load"
    assert_includes response.body, "classList.contains('home')"
  end

  test "single post renders content and falls back for unknown slug" do
    Post.create!(
      title: "Deep Dive",
      slug: "deep-dive",
      body: "## Heading\n\nBody copy here.",
      status: "published",
      published_at: Time.current
    )

    get post_path("deep-dive")
    assert_response :success
    assert_includes response.body, "Deep Dive"
    assert_includes response.body, "Heading"

    get "/missing-page"
    assert_response :not_found
    assert_includes response.body, "Not Found"
  end

  test "singular post shows edit link only when signed in" do
    post = Post.create!(
      title: "Editable Note",
      slug: "editable-note",
      body: "Body for edit link coverage.",
      status: "published",
      published_at: Time.current
    )

    get post_path(post.slug)
    assert_response :success
    assert_not_includes response.body, "post-edit-link"
    assert_not_includes response.body, edit_admin_post_path(post)

    sign_in_as(users(:one))

    get post_path(post.slug)
    assert_response :success
    assert_includes response.body, "post-edit-link"
    assert_includes response.body, edit_admin_post_path(post)
    assert_match(
      %r{entry-date.*edit-link.*post-edit-link.*#{Regexp.escape(edit_admin_post_path(post))}.*Edit}m,
      response.body
    )

    get root_path
    assert_response :success
    assert_not_includes response.body, "post-edit-link"
  end

  test "search finds posts by title" do
    Post.create!(
      title: "Unique Quince Recipe",
      slug: "quince",
      body: "Cook the fruit slowly.",
      status: "published",
      published_at: Time.current
    )

    get search_path(q: "Quince")
    assert_response :success
    assert_includes response.body, "Unique Quince Recipe"
  end

  test "tag page lists tagged posts" do
    post = Post.create!(
      title: "Tagged Note",
      slug: "tagged-note",
      body: "Hello",
      status: "published",
      published_at: Time.current
    )
    tag = Tag.create!(name: "Essays", slug: "essays")
    post.tags << tag

    get tag_path("essays")
    assert_response :success
    assert_includes response.body, "Essays"
    assert_includes response.body, "Tagged Note"
  end

  test "home infinite scroll offset follows the current page" do
    12.times do |i|
      Post.create!(
        title: "Paged #{i}",
        slug: "paged-#{i}",
        body: "Body #{i}",
        status: "published",
        published_at: i.hours.ago
      )
    end

    get root_path
    assert_response :success
    assert_includes response.body, "offset: 5"
    assert_includes response.body, "hasMore: true"

    get root_path(page: 2)
    assert_response :success
    assert_includes response.body, "offset: 10"
    assert_includes response.body, "hasMore: true"

    get root_path(page: 3)
    assert_response :success
    assert_not_includes response.body, "marmaladeInfiniteScroll"
    assert_includes response.body, "newer"
  end

  test "feed entries returns html fragments" do
    6.times do |i|
      Post.create!(
        title: "Post #{i}",
        slug: "post-#{i}",
        body: "Body #{i}",
        status: "published",
        published_at: i.hours.ago
      )
    end

    get feed_entries_path(offset: 5, per_page: 3)
    assert_response :success
    json = JSON.parse(response.body)
    assert json["html"].present?
    assert_includes json["html"], "entry-title"
    assert_equal true, json["has_more"] == false || json.key?("next_offset")
  end

  test "broken active theme falls back to bundled default" do
    broken_root = Rails.root.join("tmp", "broken-theme-#{SecureRandom.hex(4)}")
    FileUtils.mkdir_p(broken_root)
    File.write(broken_root.join("layout.liquid"), "{{ content_for_layout }}")
    # Missing other required templates for readable? — still mark as uploaded theme
    theme = Theme.create!(
      key: "broken-demo",
      name: "Broken",
      source: :uploaded,
      root_path: broken_root.to_s,
      api_version: 1,
      broken: false
    )
    # Make it look readable then break at render time
    Themes::Api::PLATFORM_TEMPLATES.each do |name|
      File.write(broken_root.join("#{name}.liquid"), "{% invalid liquid tag that fails %}")
    end

    SiteSetting.current.update!(active_theme_key: theme.key)

    Post.create!(
      title: "Fallback",
      slug: "fallback-post",
      body: "Still here",
      status: "published",
      published_at: Time.current
    )

    get root_path
    assert_response :success
    assert_includes response.body, "Fallback"
    assert_equal Theme::BUNDLED_KEY, SiteSetting.current.reload.active_theme_key
    assert theme.reload.broken?
  ensure
    FileUtils.rm_rf(broken_root) if broken_root
  end
end
