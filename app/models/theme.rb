class Theme < ApplicationRecord
  API_VERSION = 1
  BUNDLED_KEY = "default"
  REQUIRED_TEMPLATES = %w[layout home post tag search 404].freeze

  enum :source, { bundled: "bundled", uploaded: "uploaded" }, validate: true

  validates :key, presence: true, uniqueness: { case_sensitive: false }
  validates :name, presence: true
  validates :api_version, numericality: { only_integer: true, greater_than: 0 }

  after_save :clear_settings_memo!, if: :saved_change_to_settings_data?
  after_commit :clear_liquid_template_cache!, on: %i[create destroy]
  after_commit :clear_liquid_template_cache_if_files_changed!, on: :update

  scope :usable, -> { where(broken: false) }

  def self.bundled_root
    Rails.root.join("themes", BUNDLED_KEY)
  end

  # Idempotent: create once; update only when bundled metadata drifted.
  # Avoids per-request update!/validation thrash while staying safe across
  # transactional tests (no process-wide AR memo).
  def self.ensure_bundled!
    expected_root = bundled_root.to_s
    theme = find_by(key: BUNDLED_KEY)

    if theme.nil?
      theme = create!(
        key: BUNDLED_KEY,
        name: "Default",
        source: :bundled,
        root_path: expected_root,
        api_version: API_VERSION,
        broken: false,
        settings_data: "{}"
      )
    elsif theme.bundled?
      drifted = theme.root_path != expected_root || theme.broken? || theme.validation_error.present?
      theme.update!(root_path: expected_root, broken: false, validation_error: nil) if drifted
    end

    theme
  end

  # Prefer a single usable lookup. Boot/initializer already ensure_bundled!;
  # only recreate the bundled row when the configured theme is missing/unreadable.
  def self.active
    key = active_theme_key_without_attachment_preload
    theme = usable.find_by(key: key)
    return theme if theme&.readable?

    ensure_bundled!
  end

  def self.active_theme_key_without_attachment_preload
    Current.site_setting&.active_theme_key.presence ||
      SiteSetting.order(:id).limit(1).pick(:active_theme_key).presence ||
      BUNDLED_KEY
  end
  private_class_method :active_theme_key_without_attachment_preload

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
    @resolved_settings ||= settings_schema.resolve(stored_settings)
  end

  def setting(id)
    resolved_settings[id.to_s]
  end

  def update_settings!(input)
    previous_limit = setting("excerpt_word_limit")
    coerced = settings_schema.coerce_input(input)
    merged = stored_settings.merge(coerced)
    update!(settings_data: merged.to_json)
    clear_settings_memo!
    next_limit = setting("excerpt_word_limit")
    if previous_limit.to_i != next_limit.to_i
      Post.refresh_excerpts!(word_limit: next_limit || 150)
    end
  end

  def clear_settings_memo!
    @settings_schema = nil
    @resolved_settings = nil
  end

  def clear_liquid_template_cache!
    Themes::Renderer.clear_template_cache!
  end

  def clear_liquid_template_cache_if_files_changed!
    return unless saved_change_to_root_path? ||
      saved_change_to_key? ||
      saved_change_to_source? ||
      saved_change_to_broken?

    clear_liquid_template_cache!
  end
end
