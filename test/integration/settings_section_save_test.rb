require "test_helper"

class SettingsSectionSaveTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as(@user)
    @settings = SiteSetting.current
    @settings.assign_attributes(
      name: "Brand",
      newsletter_api_url: "https://api.emailoctopus.com/lists/{{list_id}}/contacts",
      newsletter_api_key: nil,
      newsletter_list_id: nil
    )
    @settings.save!(validate: false)
  end

  test "branding save succeeds even when newsletter is incompletely configured" do
    patch admin_settings_path, params: {
      section: "branding",
      site_setting: {
        name: "Updated Brand",
        description: "New tagline"
      }
    }

    assert_response :redirect
    assert_match %r{/admin/settings#branding\z}, @response.redirect_url
    @settings.reload
    assert_equal "Updated Brand", @settings.name
    assert_equal "New tagline", @settings.description
  end

  test "newsletter section still requires api key when url is set" do
    patch admin_settings_path, params: {
      section: "newsletter",
      site_setting: {
        newsletter_api_url: "https://api.emailoctopus.com/lists/{{list_id}}/contacts",
        newsletter_api_key: "",
        newsletter_list_id: "list-1"
      }
    }

    assert_response :unprocessable_entity
    assert_match(/Newsletter API key/i, flash[:alert].to_s + response.body)
  end

  test "settings page exposes simple advanced selector and per section saves" do
    get admin_settings_path
    assert_response :success
    assert_select "[data-controller=settings-mode]"
    assert_select "button", text: "Simple"
    assert_select "button", text: "Advanced"
    assert_select "input[type=submit][value='Save branding']"
    assert_select "input[type=submit][value='Save newsletter']"
  end
end
