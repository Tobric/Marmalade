require "test_helper"

class PostsSlugRedirectTest < ActionDispatch::IntegrationTest
  test "old slug permanently redirects to the new slug" do
    post = Post.create!(
      title: "Migrating",
      slug: "old-slug",
      body_markdown: "Content",
      status: "published",
      published_at: Time.current
    )
    post.update!(slug: "new-slug")

    get "/old-slug"
    assert_response :moved_permanently
    assert_redirected_to "/new-slug"

    follow_redirect!
    assert_response :success
    assert_includes response.body, "Migrating"
  end

  test "unknown slug is not found" do
    get "/does-not-exist"
    assert_response :not_found
  end

  test "draft posts are not publicly visible at their slug" do
    Post.create!(title: "Secret", slug: "secret", body_markdown: "nope", status: "draft")

    get "/secret"
    assert_response :not_found
  end
end

