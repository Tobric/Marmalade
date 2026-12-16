require "test_helper"

class Admin::PostsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as(@user)
  end

  test "signed-in admin can open the post list" do
    get admin_posts_url
    assert_response :success
    assert_select "h1", "Posts"
    assert_select "a", text: "Upload markdown", count: 0
  end

  test "new post form has markdown file picker and date-only publish field" do
    get new_admin_post_url
    assert_response :success
    assert_select "input[type=file][accept*='.md']"
    assert_select "input[type=date][name='post[published_at]']"
    assert_select "input[type=datetime-local]", count: 0
  end

  test "creates a post from the admin form" do
    assert_difference -> { Post.count }, 1 do
      post admin_posts_url, params: {
        post: {
          title: "Fresh post",
          slug: "",
          body_markdown: "Hello **there**",
          status: "draft"
        }
      }
    end

    created = Post.order(:id).last
    assert_equal "fresh-post", created.slug
    assert_redirected_to admin_posts_url
  end

  test "create rejects frontmatter in body and does not invent a slug from a filename" do
    assert_no_difference -> { Post.count } do
      post admin_posts_url, params: {
        post: {
          title: "Frontmatter post",
          slug: "kept-slug",
          body_markdown: "---\ntitle: Nope\n---\n\nBody",
          status: "draft"
        }
      }
    end
    assert_response :unprocessable_entity
    assert_select ".form-errors"
  end

  test "stores publish date at midnight without requiring a time" do
    assert_difference -> { Post.count }, 1 do
      post admin_posts_url, params: {
        post: {
          title: "Dated post",
          slug: "dated-post",
          body_markdown: "Hello",
          status: "published",
          published_at: "2026-06-15"
        }
      }
    end

    created = Post.find_by!(slug: "dated-post")
    assert_equal Date.new(2026, 6, 15), created.published_at.to_date
    assert_equal 0, created.published_at.hour
    assert_equal 0, created.published_at.min
  end

  test "preserves existing time of day when publish date is unchanged" do
    post_record = Post.create!(
      title: "Timed",
      slug: "timed-post",
      body_markdown: "Hi",
      status: "published",
      published_at: Time.zone.local(2026, 6, 15, 14, 30)
    )

    patch admin_post_url(post_record), params: {
      post: {
        title: "Timed",
        slug: "timed-post",
        body_markdown: "Hi again",
        status: "published",
        published_at: "2026-06-15"
      }
    }

    assert_redirected_to edit_admin_post_url(post_record)
    post_record.reload
    assert_equal 14, post_record.published_at.hour
    assert_equal 30, post_record.published_at.min
  end

  test "standalone markdown upload path no longer imports a post" do
    assert_no_difference -> { Post.count } do
      get "/admin/posts/upload"
    end
    assert_response :not_found
  end


  test "requires authentication" do
    sign_out
    get admin_posts_url
    assert_redirected_to new_session_url
  end
end
