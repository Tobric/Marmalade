class MoveDisplaySettingsToThemes < ActiveRecord::Migration[8.1]
  DISPLAY_COLUMNS = %w[
    excerpt_word_limit
    about_cue_enabled
    about_cue_text
    share_facebook
    share_x
    share_linkedin
  ].freeze

  def up
    add_column :themes, :settings_data, :text, default: "{}", null: false

    say_with_time "copy display SiteSetting values into active theme settings_data" do
      site = select_one("SELECT * FROM site_settings ORDER BY id ASC LIMIT 1")
      next unless site

      theme_key = site["active_theme_key"].presence || "default"
      theme = select_one("SELECT id, settings_data FROM themes WHERE key = #{quote(theme_key)} LIMIT 1")
      theme ||= select_one("SELECT id, settings_data FROM themes WHERE key = 'default' LIMIT 1")
      next unless theme

      payload = {
        "excerpt_word_limit" => site["excerpt_word_limit"],
        "about_cue_enabled" => cast_bool(site["about_cue_enabled"]),
        "about_cue_text" => site["about_cue_text"].to_s,
        "share_facebook" => cast_bool(site["share_facebook"]),
        "share_x" => cast_bool(site["share_x"]),
        "share_linkedin" => cast_bool(site["share_linkedin"])
      }

      existing = JSON.parse(theme["settings_data"].presence || "{}") rescue {}
      merged = existing.merge(payload)
      execute(
        "UPDATE themes SET settings_data = #{quote(merged.to_json)}, updated_at = #{quote(Time.current)} WHERE id = #{theme["id"].to_i}"
      )
    end

    DISPLAY_COLUMNS.each { |column| remove_column :site_settings, column }
  end

  def down
    add_column :site_settings, :excerpt_word_limit, :integer, default: 150, null: false
    add_column :site_settings, :about_cue_enabled, :boolean, default: false, null: false
    add_column :site_settings, :about_cue_text, :string, default: "About", null: false
    add_column :site_settings, :share_facebook, :boolean, default: true, null: false
    add_column :site_settings, :share_x, :boolean, default: true, null: false
    add_column :site_settings, :share_linkedin, :boolean, default: true, null: false

    site = select_one("SELECT id, active_theme_key FROM site_settings ORDER BY id ASC LIMIT 1")
    return unless site

    theme_key = site["active_theme_key"].presence || "default"
    theme = select_one("SELECT settings_data FROM themes WHERE key = #{quote(theme_key)} LIMIT 1")
    theme ||= select_one("SELECT settings_data FROM themes WHERE key = 'default' LIMIT 1")
    return unless theme

    data = JSON.parse(theme["settings_data"].presence || "{}") rescue {}
    execute <<~SQL.squish
      UPDATE site_settings SET
        excerpt_word_limit = #{Integer(data.fetch("excerpt_word_limit", 150))},
        about_cue_enabled = #{sql_bool(data.fetch("about_cue_enabled", false))},
        about_cue_text = #{quote(data.fetch("about_cue_text", "About").to_s)},
        share_facebook = #{sql_bool(data.fetch("share_facebook", true))},
        share_x = #{sql_bool(data.fetch("share_x", true))},
        share_linkedin = #{sql_bool(data.fetch("share_linkedin", true))}
      WHERE id = #{site["id"].to_i}
    SQL

    remove_column :themes, :settings_data
  end

  private

  def cast_bool(value)
    ActiveModel::Type::Boolean.new.cast(value) || false
  end

  def sql_bool(value)
    cast_bool(value) ? 1 : 0
  end
end
