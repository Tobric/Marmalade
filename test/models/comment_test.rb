require "test_helper"

class CommentTest < ActiveSupport::TestCase
  setup do
    SiteSetting.current.update!(comments_enabled: true, comments_approval_required: true)
    @post = Post.create!(
      title: "Commentable",
      slug: "commentable",
      body_markdown: "Hello world",
      status: "published",
      published_at: Time.current
    )
  end

  test "requires name and body" do
    comment = @post.comments.new(author_name: "", body: "")
    assert_not comment.valid?
    assert_includes comment.errors[:author_name], "can't be blank"
    assert_includes comment.errors[:body], "can't be blank"
  end

  test "assign_initial_status respects approval setting" do
    pending = @post.comments.new(author_name: "Ada", body: "Hi")
    pending.assign_initial_status!(approval_required: true)
    assert pending.pending?

    auto = @post.comments.new(author_name: "Ada", body: "Hi")
    auto.assign_initial_status!(approval_required: false)
    assert auto.approved?
  end

  test "rate_limited after too many from same IP" do
    ip = "203.0.113.9"
    Comment::RATE_LIMIT.times do |i|
      @post.comments.create!(
        author_name: "User #{i}",
        body: "Comment #{i}",
        status: "pending",
        ip_address: ip
      )
    end

    assert Comment.rate_limited?(ip)
    assert_not Comment.rate_limited?("203.0.113.10")
  end

  test "honeypot detection" do
    assert Comment.spammy_honeypot?("https://spam.example")
    assert_not Comment.spammy_honeypot?("")
    assert_not Comment.spammy_honeypot?(nil)
  end
end
