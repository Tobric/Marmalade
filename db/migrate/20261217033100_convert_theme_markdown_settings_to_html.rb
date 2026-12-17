class ConvertThemeMarkdownSettingsToHtml < ActiveRecord::Migration[8.1]
  class MigrationTheme < ApplicationRecord
    self.table_name = "themes"
  end

  def up
    MigrationTheme.find_each do |theme|
      markdown_ids = markdown_setting_ids_for(theme)
      next if markdown_ids.empty?

      data = JSON.parse(theme.settings_data.presence || "{}")
      next unless data.is_a?(Hash)

      changed = false
      markdown_ids.each do |key|
        value = data[key]
        next unless value.is_a?(String) && value.present?
        next if value.strip.match?(/\A</)

        data[key] = MarkdownRenderer.render(value)
        changed = true
      end

      theme.update_columns(settings_data: data.to_json) if changed
    end
  end

  def down
    # Irreversible: HTML cannot be losslessly restored to original markdown.
  end

  private

  def markdown_setting_ids_for(theme)
    root =
      if theme.source == "bundled" || theme.root_path.blank?
        Rails.root.join("themes", theme.key)
      else
        Pathname.new(theme.root_path)
      end

    path = root.join("theme.json")
    return %w[sidebar] unless path.file?

    manifest = JSON.parse(path.read)
    Array(manifest["settings"]).filter_map { |entry|
      next unless entry.is_a?(Hash)
      next unless entry["type"].to_s == "markdown"

      entry["id"].to_s.presence
    }
  rescue JSON::ParserError
    %w[sidebar]
  end
end
