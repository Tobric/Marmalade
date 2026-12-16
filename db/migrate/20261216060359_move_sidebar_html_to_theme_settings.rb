class MoveSidebarHtmlToThemeSettings < ActiveRecord::Migration[8.1]
  def up
    say_with_time "copy site_settings.sidebar_html into active theme settings_data[sidebar]" do
      site = select_one("SELECT id, active_theme_key, sidebar_html FROM site_settings ORDER BY id ASC LIMIT 1")
      next unless site

      html = site["sidebar_html"].to_s
      next if html.blank?

      theme_key = site["active_theme_key"].presence || "default"
      theme = select_one("SELECT id, settings_data FROM themes WHERE key = #{quote(theme_key)} LIMIT 1")
      theme ||= select_one("SELECT id, settings_data FROM themes WHERE key = 'default' LIMIT 1")
      next unless theme

      existing = JSON.parse(theme["settings_data"].presence || "{}") rescue {}
      # Prefer an already-migrated theme value; otherwise seed from the old HTML
      # (valid as markdown — GFM/Kramdown passes embedded HTML through).
      existing["sidebar"] = html if existing["sidebar"].to_s.blank?
      execute(
        "UPDATE themes SET settings_data = #{quote(existing.to_json)}, updated_at = #{quote(Time.current)} WHERE id = #{theme["id"].to_i}"
      )
    end

    remove_column :site_settings, :sidebar_html
  end

  def down
    add_column :site_settings, :sidebar_html, :text, default: "", null: false

    site = select_one("SELECT id, active_theme_key FROM site_settings ORDER BY id ASC LIMIT 1")
    return unless site

    theme_key = site["active_theme_key"].presence || "default"
    theme = select_one("SELECT settings_data FROM themes WHERE key = #{quote(theme_key)} LIMIT 1")
    theme ||= select_one("SELECT settings_data FROM themes WHERE key = 'default' LIMIT 1")
    return unless theme

    data = JSON.parse(theme["settings_data"].presence || "{}") rescue {}
    # Rollback stores the markdown source; admins may need to re-save after reverse.
    execute(
      "UPDATE site_settings SET sidebar_html = #{quote(data["sidebar"].to_s)} WHERE id = #{site["id"].to_i}"
    )
  end
end
