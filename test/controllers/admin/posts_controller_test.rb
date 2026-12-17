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

  test "post list includes delete with confirm for each post" do
    post_record = Post.create!(title: "Listable", slug: "listable", body: "<p>Hi</p>", status: "draft")
    get admin_posts_url
    assert_response :success
    assert_select "form[action=?][method=post]", admin_post_path(post_record) do
      assert_select "input[name=_method][value=delete]"
      assert_select "button, input[type=submit]", text: /Delete/
    end
    assert_select "form[data-turbo-confirm=?]", "Delete this post?"
  end

  test "destroys a post from the admin and returns to the list" do
    post_record = Post.create!(title: "Doomed", slug: "doomed", body: "<p>Bye</p>", status: "draft")
    assert_difference -> { Post.count }, -1 do
      delete admin_post_url(post_record)
    end
    assert_redirected_to admin_posts_url
    follow_redirect!
    assert_match(/Post deleted/, response.body)
    assert_nil Post.find_by(slug: "doomed")
  end

  test "new post form has Lexxy editor focus mode and date publish field with hidden time" do
    get new_admin_post_url
    assert_response :success
    assert_select "lexxy-editor, trix-editor, [name='post[body]']"
    assert_select "[data-controller~=focus-mode]"
    assert_select "[data-controller~=publish-schedule]"
    assert_select "[data-controller~=draft-autosave][data-draft-autosave-post-id-value=0]"
    assert_select "[data-draft-autosave-target=statusBanner]"
    assert_select "input[type=file][accept*='.md']", count: 0
    assert_select "input[type=date][name='post[published_at]']"
    assert_select ".publish-time-wrap[hidden] input[type=time][name='post[published_at_time]']"
    assert_select "input[type=datetime-local]", count: 0
  end

  test "creates a post from the admin form" do
    assert_difference -> { Post.count }, 1 do
      post admin_posts_url, params: {
        post: {
          title: "Fresh post",
          slug: "",
          body: "<p>Hello <strong>there</strong></p>",
          status: "draft"
        }
      }
    end

    created = Post.order(:id).last
    assert_equal "fresh-post", created.slug
    assert_includes created.body_html, "Hello"
    assert_redirected_to admin_posts_url
  end

  test "stores publish date at midnight without requiring a time" do
    assert_difference -> { Post.count }, 1 do
      post admin_posts_url, params: {
        post: {
          title: "Dated post",
          slug: "dated-post",
          body: "<p>Hello</p>",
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
      body: "<p>Hi</p>",
      status: "published",
      published_at: Time.zone.local(2026, 6, 15, 14, 30)
    )

    patch admin_post_url(post_record), params: {
      post: {
        title: "Timed",
        slug: "timed-post",
        body: "<p>Hi again</p>",
        status: "published",
        published_at: "2026-06-15"
      }
    }

    assert_redirected_to edit_admin_post_url(post_record)
    post_record.reload
    assert_equal 14, post_record.published_at.hour
    assert_equal 30, post_record.published_at.min
  end

  test "scheduled posts accept date and time in app timezone" do
    travel_to Time.zone.local(2026, 6, 1, 10, 0, 0) do
      assert_difference -> { Post.count }, 1 do
        post admin_posts_url, params: {
          post: {
            title: "Later",
            slug: "later-post",
            body: "<p>Soon</p>",
            status: "scheduled",
            published_at: "2026-06-20",
            published_at_time: "15:45"
          }
        }
      end

      created = Post.find_by!(slug: "later-post")
      assert created.scheduled?
      assert_equal Time.zone.local(2026, 6, 20, 15, 45), created.published_at
    end
  end

  test "scheduled edit form shows time control with existing time" do
    travel_to Time.zone.local(2026, 6, 1, 10, 0, 0) do
      post_record = Post.create!(
        title: "Queued",
        slug: "queued-post",
        body: "<p>Wait</p>",
        status: "scheduled",
        published_at: Time.zone.local(2026, 8, 1, 11, 15)
      )

      get edit_admin_post_url(post_record)
      assert_response :success
      assert_select ".publish-time-wrap:not([hidden]) input[type=time][name='post[published_at_time]'][value='11:15']"
    end
  end

  test "scheduled save without time keeps prior time of day" do
    travel_to Time.zone.local(2026, 6, 1, 10, 0, 0) do
      post_record = Post.create!(
        title: "Queued Keep",
        slug: "queued-keep",
        body: "<p>Wait</p>",
        status: "scheduled",
        published_at: Time.zone.local(2026, 8, 1, 11, 15)
      )

      patch admin_post_url(post_record), params: {
        post: {
          title: "Queued Keep",
          slug: "queued-keep",
          body: "<p>Wait</p>",
          status: "scheduled",
          published_at: "2026-08-01",
          published_at_time: ""
        }
      }

      assert_redirected_to edit_admin_post_url(post_record)
      post_record.reload
      assert_equal Time.zone.local(2026, 8, 1, 11, 15), post_record.published_at
    end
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
