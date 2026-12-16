require "test_helper"

class SlugHistoryTest < ActiveSupport::TestCase
  test "slug histories belong to a post and enforce uniqueness" do
    post = Post.create!(title: "A", slug: "a-post", body_markdown: "x", status: "draft")
    history = post.slug_histories.create!(slug: "legacy-a")

    assert_equal post, history.post
    dup = SlugHistory.new(post: post, slug: "legacy-a")
    assert_not dup.valid?
  end
end
