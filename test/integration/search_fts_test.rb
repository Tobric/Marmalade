require "test_helper"

class SearchFtsTest < ActionDispatch::IntegrationTest
  setup do
    Theme.ensure_bundled!
    SiteSetting.current.update!(name: "Search Lab", active_theme_key: "default")
  end

  test "search route finds published posts via FTS5 body match" do
    Post.create!(
      title: "Kitchen Log",
      slug: "kitchen-log",
      body_markdown: "Today I cooked bergamot marmalade slowly.",
      status: "published",
      published_at: Time.current
    )
    Post.create!(
      title: "Hidden Draft",
      slug: "hidden-draft",
      body_markdown: "bergamot marmalade draft",
      status: "draft"
    )

    get search_path(q: "bergamot")
    assert_response :success
    assert_includes response.body, "Kitchen Log"
    assert_not_includes response.body, "Hidden Draft"
  end

  test "empty search shows prompt without error" do
    get search_path
    assert_response :success
    assert_includes response.body, "Search"
  end
end
