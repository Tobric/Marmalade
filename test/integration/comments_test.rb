require "test_helper"

class CommentsTest < ActionDispatch::IntegrationTest
  setup do
    Theme.ensure_bundled!
    SiteSetting.current.update!(
      comments_enabled: true,
      comments_approval_required: true,
      active_theme_key: "default"
    )
    @post = Post.create!(
      title: "Open Thread",
      slug: "open-thread",
      body_markdown: "Discuss freely.",
      status: "published",
      published_at: Time.current
    )
  end

  test "post page lazy-loads comments turbo frame when enabled" do
    get post_path(@post.slug)
    assert_response :success
    assert_includes response.body, 'id="post-comments"'
    assert_includes response.body, post_comments_path(@post.slug)
    assert_includes response.body, "turbo.min"
  end

  test "comments frame lists approved comments and accepts pending submissions" do
    @post.comments.create!(author_name: "Approved Ann", body: "Already live", status: "approved")

    get post_comments_path(@post.slug)
    assert_response :success
    assert_includes response.body, "Approved Ann"
    assert_includes response.body, "Leave a comment"

    assert_difference -> { Comment.count }, 1 do
      post post_comments_path(@post.slug), params: {
        comment: { author_name: "Bob", author_email: "bob@example.com", body: "Needs review", website: "" }
      }
    end
    assert_response :success
    assert_includes response.body, "awaiting moderation"
    assert Comment.last.pending?
    assert_not_includes response.body, "Needs review"
  end

  test "auto-approve publishes immediately" do
    SiteSetting.current.update!(comments_approval_required: false)

    post post_comments_path(@post.slug), params: {
      comment: { author_name: "Cara", body: "Live now", website: "" }
    }
    assert_response :success
    assert Comment.last.approved?
    assert_includes response.body, "Live now"
    assert_includes response.body, "your comment is live"
  end

  test "honeypot silently drops spam without creating a comment" do
    assert_no_difference -> { Comment.count } do
      post post_comments_path(@post.slug), params: {
        comment: { author_name: "Bot", body: "Buy now", website: "https://spam.example" }
      }
    end
    assert_response :success
  end

  test "admin can approve and reject from moderation inbox" do
    comment = @post.comments.create!(author_name: "Waiter", body: "Please approve", status: "pending")
    sign_in_as(users(:one))

    get admin_comments_path
    assert_response :success
    assert_includes response.body, "Please approve"

    post approve_admin_comment_path(comment)
    assert_redirected_to admin_comments_path
    assert comment.reload.approved?

    other = @post.comments.create!(author_name: "Nope", body: "Bad", status: "pending")
    post reject_admin_comment_path(other)
    assert other.reload.rejected?
  end

  test "comments stay persisted when approval is required (no SMTP needed)" do
    post post_comments_path(@post.slug), params: {
      comment: { author_name: "Dana", body: "Inbox me", website: "" }
    }
    assert_equal 1, Comment.pending.count
    assert_equal "Dana", Comment.pending.last.author_name
  end
end
