require "test_helper"

class Themes::SettingsSchemaTest < ActiveSupport::TestCase
  test "loads default theme settings with defaults" do
    Theme.ensure_bundled!
    schema = Themes::SettingsSchema.load(Theme.active)

    assert schema.valid?
    assert_equal 7, schema.settings.size
    assert_equal "rich_text", schema.find("sidebar").type
    assert_equal 150, schema.find("excerpt_word_limit").default
    assert_equal false, schema.find("about_cue_enabled").default
    assert_equal "About", schema.find("about_cue_text").default
    assert_equal true, schema.find("share_facebook").default
  end

  test "resolve merges stored values over defaults" do
    Theme.ensure_bundled!
    theme = Theme.active
    theme.update!(settings_data: { excerpt_word_limit: 80, about_cue_enabled: true }.to_json)

    values = theme.resolved_settings
    assert_equal 80, values["excerpt_word_limit"]
    assert_equal true, values["about_cue_enabled"]
    assert_equal "About", values["about_cue_text"]
    assert_equal true, values["share_x"]
  end

  test "rejects invalid setting type" do
    dir = Rails.root.join("tmp", "theme-schema-#{SecureRandom.hex(4)}")
    FileUtils.mkdir_p(dir)
    File.write(dir.join("theme.json"), {
      name: "Bad",
      api_version: 1,
      settings: [ { id: "foo", type: "color", label: "Foo", default: "#fff" } ]
    }.to_json)

    schema = Themes::SettingsSchema.load(dir)
    assert_not schema.valid?
    assert_match(/invalid type/, schema.errors.join(" "))
  ensure
    FileUtils.rm_rf(dir) if dir
  end
end
