require "test_helper"

class Posts::SearchIndexTest < ActiveSupport::TestCase
  test "indexes published posts and finds by body terms" do
    Post.create!(
      title: "Morning Notes",
      slug: "morning-notes",
      body_markdown: "A peculiar marmalade recipe with ginger.",
      status: "published",
      published_at: Time.current
    )
    Post.create!(
      title: "Draft Only",
      slug: "draft-only",
      body_markdown: "marmalade should not appear",
      status: "draft"
    )

    results = Posts::SearchIndex.search("marmalade", limit: 10)
    assert_equal [ "Morning Notes" ], results.map(&:title)
    assert_equal 1, Posts::SearchIndex.count("marmalade")
  end

  test "removes unpublished posts from the index on save" do
    post = Post.create!(
      title: "Visible Quince",
      slug: "visible-quince",
      body_markdown: "Quince paste ideas",
      status: "published",
      published_at: Time.current
    )
    assert_equal 1, Posts::SearchIndex.count("quince")

    post.update!(status: "draft")
    assert_equal 0, Posts::SearchIndex.count("quince")
  end

  test "ignores empty or operator-only queries" do
    assert_equal 0, Posts::SearchIndex.count("***")
    assert_empty Posts::SearchIndex.search("a", limit: 5)
  end
end
