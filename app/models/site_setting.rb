class SiteSetting < ApplicationRecord
  DEFAULT_THEME_KEY = "default"
  NEWSLETTER_HTTP_METHODS = %w[POST PUT PATCH].freeze
  EMAILOCTOPUS_API_HOST = "api.emailoctopus.com"
  DEFAULT_EMAILOCTOPUS_API_URL = "https://api.emailoctopus.com/lists/{{list_id}}/contacts"
  DEFAULT_NEWSLETTER_JSON_BODY = "{\"email_address\":\"{{email}}\",\"status\":\"subscribed\"}"
  DEFAULT_NEWSLETTER_AUTH_VALUE = "Bearer {{api_key}}"
  DEFAULT_NEWSLETTER_SUCCESS = "Thanks. You are subscribed."
  DEFAULT_NEWSLETTER_ERROR = "Sorry, the signup could not be completed. Please try again."
  SITE_URL_ENV = "MARMALADE_SITE_URL"
  SCHEMA_ENTITY_TYPES = %w[Person Organization].freeze

  SECTIONS = {
    branding: %i[name description profile_image profile_image_alt],
    menu: %i[menu_json],
    theme: %i[active_theme_key],
    comments: %i[comments_enabled comments_approval_required],
    seo: %i[
      site_url title meta_description sitemap_enabled
      schema_entity_type author_name author_url author_same_as
    ],
    newsletter: %i[
      newsletter_api_url newsletter_api_key newsletter_list_id newsletter_http_method
      newsletter_auth_header newsletter_auth_value_template newsletter_json_body
      newsletter_success_message newsletter_error_message
    ],
    smtp: %i[
      email_delivery email_api_provider email_api_key
      smtp_host smtp_port smtp_username smtp_password smtp_from_address
    ],
    advanced: %i[header_scripts]
  }.freeze

  EMAIL_DELIVERIES = %w[smtp http_api].freeze
  EMAIL_API_PROVIDERS = %w[resend brevo sendgrid mailgun].freeze

  encrypts :smtp_username, :smtp_password
  encrypts :email_api_key
  encrypts :newsletter_api_key

  has_one_attached :profile_image
  before_validation :normalize_site_url
  before_validation :normalize_author_url
  before_validation :normalize_schema_entity_type
  before_validation :normalize_newsletter_emailoctopus_settings
  after_save :queue_profile_image_variant
  after_commit :enqueue_queued_profile_image_variant, on: %i[create update]
  after_commit :apply_public_url_options!, on: %i[create update]
  after_commit :apply_smtp_config!, on: %i[create update]
  after_commit :clear_current_site_setting_memo, on: %i[create update destroy]

  attr_accessor :validation_section

  validates :name, presence: true, if: -> { section_includes?(:branding) }
  validates :active_theme_key, presence: true, if: -> { section_includes?(:theme) }
  validates :email_delivery, inclusion: { in: EMAIL_DELIVERIES },
            if: -> { section_includes?(:smtp) }
  validates :email_api_provider, inclusion: { in: EMAIL_API_PROVIDERS },
            if: -> { section_includes?(:smtp) }
  validates :smtp_port, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 65_535 },
            if: -> { section_includes?(:smtp) }
  validates :smtp_from_address, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true,
            if: -> { section_includes?(:smtp) }
  validates :newsletter_http_method, inclusion: { in: NEWSLETTER_HTTP_METHODS }, allow_blank: true,
            if: -> { section_includes?(:newsletter) }
  validates :schema_entity_type, inclusion: { in: SCHEMA_ENTITY_TYPES },
            if: -> { section_includes?(:seo) }
  validate :smtp_fields_consistent, if: :should_validate_smtp_consistency?
  validate :newsletter_fields_consistent, if: :should_validate_newsletter_consistency?
  validate :site_url_must_be_absolute_http_url, if: -> { section_includes?(:seo) }
  validate :author_url_must_be_absolute_http_url, if: -> { section_includes?(:seo) }
  validate :profile_image_must_be_jpeg_or_png, if: -> { section_includes?(:branding) }

  def self.current
    Current.site_setting ||= with_attached_profile_image.first || create!(name: "Marmalade")
  end

  def self.reset_current!
    Current.site_setting = nil
  end

  # Absolute public host for canonical / OG / sitemap / feed / share / mailer links.
  # Site setting wins; otherwise MARMALADE_SITE_URL. Blank → request host (local dev).
  def self.configured_site_url
    current.site_url.to_s.strip.presence || ENV[SITE_URL_ENV].to_s.strip.presence
  end

  def self.public_url_options
    current.public_url_options
  end

  def self.parse_url_options(url)
    raw = url.to_s.strip
    return {} if raw.blank?

    uri = URI.parse(raw)
    return {} unless uri.is_a?(URI::HTTP) && uri.host.present?

    # Always set :port so request port (e.g. 3000) cannot leak into absolute URLs.
    { host: uri.host, protocol: uri.scheme, port: uri.port }
  rescue URI::InvalidURIError
    {}
  end

  # Captured once at boot — ActionMailer::Base.default_url_options often aliases the
  # config hash, so in-place deletes would empty the environment fallback too.
  def self.capture_mailer_url_fallback!
    raw = Rails.application.config.action_mailer.default_url_options
    @mailer_url_fallback = (raw.present? ? raw.dup : { host: "localhost" }).freeze
  end

  def self.mailer_url_fallback
    @mailer_url_fallback || { host: "localhost" }
  end

  def self.apply_public_url_options!
    opts = public_url_options
    route_opts = Rails.application.routes.default_url_options.except(:host, :protocol, :port)

    if opts.present?
      Rails.application.routes.default_url_options = route_opts.merge(opts)
      ActionMailer::Base.default_url_options = mailer_url_fallback.merge(opts)
    else
      Rails.application.routes.default_url_options = route_opts
      ActionMailer::Base.default_url_options = mailer_url_fallback.dup
    end
  end

  # EmailOctopus docs advertise the API host; paste of host-only 404s on subscribe.
  def self.normalize_newsletter_api_url(url)
    raw = url.to_s.strip
    return raw if raw.blank?

    uri = URI.parse(raw)
    return raw unless uri.is_a?(URI::HTTP) && uri.host == EMAILOCTOPUS_API_HOST

    path = uri.path.to_s
    return DEFAULT_EMAILOCTOPUS_API_URL if path.blank? || path == "/"

    raw
  rescue URI::InvalidURIError
    raw
  end

  # When validation_section is blank (bootstrap / console), run checks for that
  # attribute group. When a section is set, only that section’s validations run.
  def section_includes?(name)
    validation_section.blank? || validation_section.to_s == name.to_s
  end

  def section?(name)
    section_includes?(name)
  end

  def should_validate_newsletter_consistency?
    return true if validation_section.to_s == "newsletter"
    return false if validation_section.present?

    will_save_change_to_newsletter_api_url? ||
      will_save_change_to_newsletter_api_key? ||
      will_save_change_to_newsletter_list_id?
  end

  def should_validate_smtp_consistency?
    return true if validation_section.to_s == "smtp"
    return false if validation_section.present?

    will_save_change_to_email_delivery? ||
      will_save_change_to_email_api_provider? ||
      will_save_change_to_email_api_key? ||
      will_save_change_to_smtp_host? ||
      will_save_change_to_smtp_from_address?
  end

  def profile_image_url(view_context = nil)
    return nil unless profile_image.attached?
    return nil unless view_context

    view_context.rails_blob_url(profile_image)
  end

  def public_url_options
    self.class.parse_url_options(site_url.to_s.strip.presence || ENV[SITE_URL_ENV].to_s.strip.presence)
  end

  # Homepage document title only. Blank falls back to the brand name.
  def effective_title
    title.to_s.presence || name
  end

  # Homepage meta description. Blank falls back to the tagline.
  def effective_meta_description
    meta_description.to_s.presence || description.to_s
  end

  def schema_entity_person?
    schema_entity_type.to_s == "Person"
  end

  # Homepage schema.org type: ProfilePage for Person blogs, WebSite for Organization.
  def homepage_schema_type
    schema_entity_person? ? "ProfilePage" : "WebSite"
  end

  # JSON-LD author / mainEntity name. Blank falls back to the site name.
  def effective_author_name
    author_name.to_s.strip.presence || name
  end

  # JSON-LD author / entity URL. Blank falls back to the public site root.
  def effective_author_url(view_context = nil)
    author_url.to_s.strip.presence || view_context&.root_url
  end

  # one URL per line (or comma-separated) for schema.org sameAs.
  def author_same_as_urls
    author_same_as.to_s.split(/[\n,]+/).map(&:strip).reject(&:blank?).uniq
  end

  # Blank alt falls back to "<site name> profile".
  def effective_profile_image_alt
    profile_image_alt.to_s.presence || "#{name} profile"
  end

  def document_title_for_home
    effective_title
  end

  # Post SEO/title with site name suffix (not homepage site title).
  def document_title_for_post(post)
    "#{post.effective_seo_title} — #{name}"
  end

  def menu
    JSON.parse(menu_json.presence || "[]")
  rescue JSON::ParserError
    []
  end

  def menu=(items)
    self.menu_json = Array(items).map { |item|
      {
        "title" => item[:title] || item["title"],
        "url" => item[:url] || item["url"]
      }.compact
    }.to_json
  end

  def smtp_configured?
    smtp_host.to_s.strip.present? && smtp_from_address.to_s.strip.present?
  end

  def http_api_configured?
    email_api_key.to_s.strip.present? && smtp_from_address.to_s.strip.present?
  end

  def email_configured?
    http_api_delivery? ? http_api_configured? : smtp_configured?
  end

  def http_api_delivery?
    email_delivery.to_s == SmtpConfig::DELIVERY_HTTP_API
  end

  def smtp_password_set?
    smtp_password.present?
  end

  def email_api_key_set?
    email_api_key.present?
  end

  def newsletter_configured?
    newsletter_api_url.to_s.strip.present? && newsletter_api_key.to_s.strip.present?
  end

  def newsletter_api_key_set?
    newsletter_api_key.present?
  end

  def newsletter_public_message(status)
    case status.to_s
    when "success"
      { "type" => "success", "text" => newsletter_success_message.presence || DEFAULT_NEWSLETTER_SUCCESS }
    when "invalid"
      { "type" => "error", "text" => "Please enter a valid email address." }
    when "error"
      { "type" => "error", "text" => newsletter_error_message.presence || DEFAULT_NEWSLETTER_ERROR }
    end
  end

  private

  def normalize_site_url
    self.site_url = site_url.to_s.strip
    self.site_url = site_url.chomp("/") if site_url.present?
  end

  def normalize_author_url
    self.author_url = author_url.to_s.strip
    self.author_url = author_url.chomp("/") if author_url.present?
  end

  def normalize_schema_entity_type
    value = schema_entity_type.to_s.strip
    self.schema_entity_type = value.presence || "Person"
  end

  def site_url_must_be_absolute_http_url
    return if site_url.blank?

    uri = URI.parse(site_url)
    unless uri.is_a?(URI::HTTP) && uri.host.present? && uri.path.to_s.delete("/").blank? && uri.query.nil? && uri.fragment.nil?
      errors.add(:site_url, "must be an absolute http(s) origin like https://example.com")
    end
  rescue URI::InvalidURIError
    errors.add(:site_url, "must be an absolute http(s) origin like https://example.com")
  end

  def author_url_must_be_absolute_http_url
    return if author_url.blank?

    uri = URI.parse(author_url)
    unless uri.is_a?(URI::HTTP) && uri.host.present?
      errors.add(:author_url, "must be an absolute http(s) URL")
    end
  rescue URI::InvalidURIError
    errors.add(:author_url, "must be an absolute http(s) URL")
  end

  def apply_public_url_options!
    self.class.apply_public_url_options!
  end

  def apply_smtp_config!
    SmtpConfig.apply!
  end

  def smtp_fields_consistent
    if http_api_delivery?
      return if email_api_key.blank? && smtp_from_address.blank?
      return if http_api_configured?

      errors.add(:base, "API key and from address are both required for HTTPS email delivery")
      return
    end

    return if smtp_host.blank? && smtp_from_address.blank?
    return if smtp_configured?

    errors.add(:base, "SMTP host and from address are both required to enable email delivery")
  end

  def newsletter_fields_consistent
    url = newsletter_api_url.to_s.strip
    return if url.blank?

    if newsletter_api_key.to_s.strip.blank?
      errors.add(:base, "Newsletter API key is required when an API URL is set")
    end

    if url.include?("{{list_id}}") && newsletter_list_id.to_s.strip.blank?
      errors.add(:newsletter_list_id, "is required when the API URL uses {{list_id}}")
    end
  end

  def normalize_newsletter_emailoctopus_settings
    return unless section?(:newsletter) || validation_section.blank?

    original = newsletter_api_url.to_s.strip
    normalized = self.class.normalize_newsletter_api_url(original)
    return if normalized == original

    self.newsletter_api_url = normalized
    # Host-only pastes almost always mean the EmailOctopus upsert example (PUT).
    self.newsletter_http_method = "PUT" if newsletter_http_method.to_s.upcase == "POST"
  end

  def queue_profile_image_variant
    @process_profile_image_variant =
      attachment_changes["profile_image"].is_a?(ActiveStorage::Attached::Changes::CreateOne)
  end

  def enqueue_queued_profile_image_variant
    return unless @process_profile_image_variant
    return unless profile_image.attached?

    VariantsProcessJob.perform_later(blob_id: profile_image.blob_id)
  ensure
    @process_profile_image_variant = false
  end

  def clear_current_site_setting_memo
    self.class.reset_current!
  end

  def profile_image_must_be_jpeg_or_png
    return unless profile_image.attached?
    return if Images::Variants.allowed_content_type?(profile_image.content_type)

    errors.add(:profile_image, "must be a JPEG or PNG image")
  end
end
