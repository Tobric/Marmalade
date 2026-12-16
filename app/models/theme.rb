class Theme < ApplicationRecord
  API_VERSION = 1
  BUNDLED_KEY = "default"
  REQUIRED_TEMPLATES = %w[layout home post tag search 404].freeze

  enum :source, { bundled: "bundled", uploaded: "uploaded" }, validate: true

  validates :key, presence: true, uniqueness: { case_sensitive: false }
  validates :name, presence: true
  validates :api_version, numericality: { only_integer: true, greater_than: 0 }

  scope :usable, -> { where(broken: false) }

  def self.bundled_root
    Rails.root.join("themes", BUNDLED_KEY)
  end

  def self.ensure_bundled!
    find_or_create_by!(key: BUNDLED_KEY) do |theme|
      theme.name = "Default"
      theme.source = :bundled
      theme.root_path = bundled_root.to_s
      theme.api_version = API_VERSION
      theme.broken = false
      theme.settings_data = "{}"
    end.tap do |theme|
      theme.update!(root_path: bundled_root.to_s, broken: false, validation_error: nil) if theme.bundled?
    end
  end

  def self.active
    ensure_bundled!
    settings = SiteSetting.current
    theme = usable.find_by(key: settings.active_theme_key)
    return theme if theme&.readable?

    ensure_bundled!
  end

  def absolute_root
    path = root_path.presence || (bundled? ? self.class.bundled_root.to_s : nil)
    return nil if path.blank?

    Pathname.new(path)
  end

  def readable?
    root = absolute_root
    return false unless root&.directory?

    REQUIRED_TEMPLATES.all? { |name| root.join("#{name}.liquid").file? || root.join("templates", "#{name}.liquid").file? }
  end

  def asset_path(*parts)
    absolute_root&.join("assets", *parts)
  end

  def mark_broken!(message)
    update!(broken: true, validation_error: message.to_s)
  end

  def settings_schema
    @settings_schema ||= Themes::SettingsSchema.load(self)
  end

  def stored_settings
    JSON.parse(settings_data.presence || "{}")
  rescue JSON::ParserError
    {}
  end

  def resolved_settings
    settings_schema.resolve(stored_settings)
  end

  def setting(id)
    resolved_settings[id.to_s]
  end

  def update_settings!(input)
    coerced = settings_schema.coerce_input(input)
    merged = stored_settings.merge(coerced)
    update!(settings_data: merged.to_json)
  end
end
