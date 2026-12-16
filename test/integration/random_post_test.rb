require "test_helper"

class RandomPostTest < ActionDispatch::IntegrationTest
  test "redirects to a random publicly visible post" do
    visible = Post.create!(
      title: "Visible",
      slug: "visible-post",
      body_markdown: "hello",
      status: "published",
      published_at: Time.current
    )
    Post.create!(
      title: "Hidden",
      slug: "hidden-draft",
      body_markdown: "nope",
      status: "draft"
    )

    get random_path
    assert_response :found
    assert_redirected_to post_path(visible.slug)

    follow_redirect!
    assert_response :success
    assert_includes response.body, "Visible"
  end

  test "redirects home when no publicly visible posts exist" do
    Post.create!(title: "Draft Only", slug: "draft-only", body_markdown: "x", status: "draft")

    get random_path
    assert_response :found
    assert_redirected_to root_path
  end

  test "default theme header includes the random post button" do
    get root_path
    assert_response :success
    assert_includes response.body, 'id="random-post"'
    assert_includes response.body, 'href="/random"'
    assert_includes response.body, "Random Post"
  end
end
