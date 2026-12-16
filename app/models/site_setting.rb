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

  encrypts :smtp_username, :smtp_password
  encrypts :newsletter_api_key

  has_one_attached :profile_image
  before_validation :normalize_site_url
  before_validation :normalize_newsletter_emailoctopus_settings
  after_commit :process_profile_image_variants, on: %i[create update]
  after_commit :apply_public_url_options!, on: %i[create update]

  validates :name, presence: true
  validates :active_theme_key, presence: true
  validates :smtp_port, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 65_535 }
  validates :smtp_from_address, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :newsletter_http_method, inclusion: { in: NEWSLETTER_HTTP_METHODS }, allow_blank: true
  validate :smtp_fields_consistent
  validate :newsletter_fields_consistent
  validate :site_url_must_be_absolute_http_url
  validate :profile_image_must_be_jpeg_or_png


  def self.current
    first || create!(name: "Marmalade")
  end

  # Absolute public host for canonical / OG / sitemap / feed / share / mailer links.
  # Site setting wins; otherwise MARMALADE_SITE_URL. Blank → request host (local dev).
  def self.configured_site_url
    current.site_url.to_s.strip.presence || ENV[SITE_URL_ENV].to_s.strip.presence
  end

  def self.public_url_options
    parse_url_options(configured_site_url)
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

  def smtp_password_set?
    smtp_password.present?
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

  def site_url_must_be_absolute_http_url
    return if site_url.blank?

    uri = URI.parse(site_url)
    unless uri.is_a?(URI::HTTP) && uri.host.present? && uri.path.to_s.delete("/").blank? && uri.query.nil? && uri.fragment.nil?
      errors.add(:site_url, "must be an absolute http(s) origin like https://example.com")
    end
  rescue URI::InvalidURIError
    errors.add(:site_url, "must be an absolute http(s) origin like https://example.com")
  end

  def apply_public_url_options!
    self.class.apply_public_url_options!
  end

  def smtp_fields_consistent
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
    original = newsletter_api_url.to_s.strip
    normalized = self.class.normalize_newsletter_api_url(original)
    return if normalized == original

    self.newsletter_api_url = normalized
    # Host-only pastes almost always mean the EmailOctopus upsert example (PUT).
    self.newsletter_http_method = "PUT" if newsletter_http_method.to_s.upcase == "POST"
  end


  def process_profile_image_variants
    Images::Variants.process!(profile_image) if profile_image.attached?
  end

  def profile_image_must_be_jpeg_or_png
    return unless profile_image.attached?
    return if Images::Variants.allowed_content_type?(profile_image.content_type)

    errors.add(:profile_image, "must be a JPEG or PNG image")
  end
end
