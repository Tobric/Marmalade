require "test_helper"

class ThemeSettingsTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as(@user)
    Theme.ensure_bundled!
    @settings = SiteSetting.current
    @settings.update!(name: "Marmalade", active_theme_key: "default")
    @theme = Theme.active
    @theme.update!(settings_data: "{}")
  end

  test "admin settings shows theme settings instead of display or sidebar html" do
    get admin_settings_path
    assert_response :success
    assert_select "section#theme-settings h2", text: "Theme Settings"
    assert_select "section#display", count: 0
    assert_select "textarea[name='site_setting[sidebar_html]']", count: 0
    assert_select "textarea[name='theme_settings[sidebar]']"
    assert_select "[data-controller=markdown-editor] textarea[name='theme_settings[sidebar]']"
    assert_select "input[name='theme_settings[excerpt_word_limit]']"
    assert_select "input[name='theme_settings[about_cue_enabled]']"
    assert_select "input[name='theme_settings[about_cue_text]']"
  end

  test "admin can save theme settings per theme" do
    patch admin_settings_path, params: {
      site_setting: {
        name: @settings.name,
        active_theme_key: @settings.active_theme_key
      },
      theme_settings_theme_key: @theme.key,
      theme_settings: {
        sidebar: "Hello **world**",
        excerpt_word_limit: "42",
        about_cue_enabled: "1",
        about_cue_text: "Read more",
        share_facebook: "0",
        share_x: "1",
        share_linkedin: "0"
      }
    }

    assert_redirected_to admin_settings_path
    @theme.reload
    assert_equal "Hello **world**", @theme.setting("sidebar")
    assert_equal 42, @theme.setting("excerpt_word_limit")
    assert_equal true, @theme.setting("about_cue_enabled")
    assert_equal "Read more", @theme.setting("about_cue_text")
    assert_equal false, @theme.setting("share_facebook")
    assert_equal true, @theme.setting("share_x")
    assert_equal false, @theme.setting("share_linkedin")
  end

  test "theme settings appear in liquid as theme.settings" do
    @theme.update_settings!(
      "about_cue_enabled" => true,
      "about_cue_text" => "About me",
      "sidebar" => "Hello **world**"
    )

    get root_path
    assert_response :success
    assert_includes response.body, "sidebar-about-cue"
    assert_includes response.body, "About me"
    assert_includes response.body, 'id="sidebar"'
    assert_includes response.body, "<strong>world</strong>"
  end

  test "about cue stays off when sidebar content is blank" do
    @theme.update_settings!(
      "about_cue_enabled" => true,
      "about_cue_text" => "About me",
      "sidebar" => ""
    )

    get root_path
    assert_response :success
    assert_not_includes response.body, "sidebar-about-cue"
  end

  test "excerpt word limit comes from active theme settings" do
    @theme.update_settings!("excerpt_word_limit" => 5)
    Post.create!(
      title: "Wordy",
      slug: "wordy",
      body_markdown: "one two three four five six seven eight nine ten",
      status: "published",
      published_at: Time.current
    )

    get root_path
    assert_response :success
    assert_includes response.body, "Wordy"
  end

  test "switching themes keeps settings isolated" do
    other_root = Rails.root.join("tmp", "theme-settings-#{SecureRandom.hex(4)}")
    FileUtils.mkdir_p(other_root)
    FileUtils.cp_r(Theme.bundled_root.children, other_root)
    File.write(other_root.join("theme.json"), {
      name: "Other",
      key: "other-settings",
      api_version: 1,
      settings: [
        { id: "excerpt_word_limit", type: "integer", label: "Excerpt word limit", default: 99 },
        { id: "accent", type: "string", label: "Accent", default: "blue" }
      ]
    }.to_json)

    other = Theme.create!(
      key: "other-settings",
      name: "Other",
      source: :uploaded,
      root_path: other_root.to_s,
      api_version: 1,
      broken: false,
      settings_data: { accent: "green" }.to_json
    )

    @theme.update_settings!("excerpt_word_limit" => 33)

    patch admin_settings_path, params: {
      site_setting: {
        name: @settings.name,
        active_theme_key: other.key
      },
      theme_settings_theme_key: @theme.key,
      theme_settings: {
        sidebar: "",
        excerpt_word_limit: "33",
        about_cue_enabled: "0",
        about_cue_text: "About",
        share_facebook: "1",
        share_x: "1",
        share_linkedin: "1"
      }
    }
    assert_redirected_to admin_settings_path

    get admin_settings_path
    assert_response :success
    assert_select "input[name='theme_settings[accent]'][value=green]"
    assert_select "input[name='theme_settings[excerpt_word_limit]'][value='99']"
    assert_equal 33, @theme.reload.setting("excerpt_word_limit")
    assert_equal "green", other.reload.setting("accent")
  ensure
    FileUtils.rm_rf(other_root) if other_root
  end
end
