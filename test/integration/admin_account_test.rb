require "test_helper"

class AdminAccountTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as(@user)
  end

  test "requires authentication" do
    sign_out
    get admin_account_path
    assert_redirected_to new_session_path
  end

  test "shows account form for signed-in admin" do
    get admin_account_path
    assert_response :success
    assert_select "input[name='user[email_address]'][value=?]", @user.email_address
    assert_select "input[name='user[current_password]']"
    assert_select "input[name='user[password]']"
    assert_select "input[name='user[password_confirmation]']"
    assert_select "input[type=submit][value=?]", "Save email"
    assert_select "input[type=submit][value=?]", "Update password"
    # Account page must not wrap fields in settings-section-body (CSS display:none).
    assert_select ".settings-section-body", count: 0
  end

  test "updates email address" do
    patch admin_account_path, params: {
      section: "email",
      user: { email_address: "toby@example.com" }
    }

    assert_redirected_to admin_account_path
    follow_redirect!
    assert_match(/Email updated/, flash[:notice].to_s)
    assert_equal "toby@example.com", @user.reload.email_address
  end

  test "rejects invalid email" do
    patch admin_account_path, params: {
      section: "email",
      user: { email_address: "not-an-email" }
    }

    assert_response :unprocessable_entity
    assert_equal "one@example.com", @user.reload.email_address
  end

  test "rejects taken email" do
    patch admin_account_path, params: {
      section: "email",
      user: { email_address: users(:two).email_address }
    }

    assert_response :unprocessable_entity
    assert_equal "one@example.com", @user.reload.email_address
  end

  test "updates password with current password confirmation" do
    other_session = @user.sessions.create!

    assert_changes -> { @user.reload.password_digest } do
      patch admin_account_path, params: {
        section: "password",
        user: {
          current_password: "password",
          password: "new-secret",
          password_confirmation: "new-secret"
        }
      }
    end

    assert_redirected_to admin_account_path
    assert @user.authenticate("new-secret")
    assert_not Session.exists?(other_session.id)
    assert Session.exists?(Current.session.id)
  end

  test "rejects password change with wrong current password" do
    assert_no_changes -> { @user.reload.password_digest } do
      patch admin_account_path, params: {
        section: "password",
        user: {
          current_password: "wrong",
          password: "new-secret",
          password_confirmation: "new-secret"
        }
      }
    end

    assert_response :unprocessable_entity
    assert_match(/Current password is incorrect/, flash[:alert].to_s)
  end

  test "rejects password change when confirmation mismatches" do
    assert_no_changes -> { @user.reload.password_digest } do
      patch admin_account_path, params: {
        section: "password",
        user: {
          current_password: "password",
          password: "new-secret",
          password_confirmation: "different"
        }
      }
    end

    assert_response :unprocessable_entity
  end
end
