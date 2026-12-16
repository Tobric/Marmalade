class Post < ApplicationRecord
  include SlugNormalizable

  IMAGE_CONTENT_TYPES = Images::Variants::ALLOWED_CONTENT_TYPES

  has_many :slug_histories, dependent: :destroy
  has_many :post_tags, dependent: :destroy
  has_many :tags, through: :post_tags
  has_many :comments, dependent: :destroy
  has_one_attached :featured_image
  has_one_attached :social_image
  has_many_attached :images

  after_commit :process_image_variants, on: %i[create update]

  enum :status, {
    draft: "draft",
    published: "published",
    scheduled: "scheduled"
  }, validate: true

  before_validation :assign_generated_slug, on: :create, if: -> { slug.blank? }
  before_validation :normalize_slug_value, if: -> { slug.present? && will_save_change_to_slug? }
  before_validation :apply_status_timestamps
  before_save :render_body_html
  before_update :record_slug_history, if: :will_save_change_to_slug?
  after_save :reclaim_slug_from_history
  after_save :sync_search_index
  after_destroy :remove_search_index

  validates :title, presence: true
  validates :slug, presence: true, uniqueness: { case_sensitive: false }
  validates :slug, format: { with: SLUG_FORMAT, message: "must be lowercase letters, numbers, and hyphens" }, allow_blank: true
  validate :slug_must_not_be_reserved
  validate :slug_must_be_globally_unique
  validate :scheduled_requires_future_published_at
  validate :published_requires_published_at
  validate :body_must_not_contain_frontmatter
  validate :attached_images_must_be_jpeg_or_png

  scope :newest_first, -> {
    order(Arel.sql("COALESCE(posts.published_at, posts.created_at) DESC"), id: :desc)
  }
  scope :publicly_visible, -> {
    where(status: [ statuses[:published], statuses[:scheduled] ])
      .where("posts.published_at IS NOT NULL AND posts.published_at <= ?", Time.current)
  }
  scope :in_sitemap, -> { publicly_visible.where(exclude_from_sitemap: false) }

  def self.find_public_by_slug(slug)
    publicly_visible.find_by(slug: slug)
  end

  def publicly_visible?
    return false unless published? || scheduled?
    published_at.present? && published_at <= Time.current
  end

  def effective_seo_title
    seo_title.presence || title
  end

  def effective_seo_description
    seo_description.presence || excerpt_from_body
  end

  def effective_canonical_url(default_url)
    canonical_url.presence || default_url
  end

  # Prefer a dedicated social share image; fall back to the featured image.
  def effective_og_image_url(view_context = nil)
    return nil unless view_context

    if social_image.attached?
      return view_context.rails_blob_url(social_image)
    end

    return nil unless featured_image.attached?

    view_context.rails_blob_url(featured_image)
  end

  # Blank alt falls back to the post title for featured/social; additional images stay blank.
  def effective_featured_image_alt
    featured_image_alt.to_s.presence || title.to_s
  end

  def effective_social_image_alt
    social_image_alt.to_s.presence || title.to_s
  end

  def images_alt_map
    JSON.parse(images_alts.presence || "{}")
  rescue JSON::ParserError
    {}
  end

  def images_alt_map=(hash)
    cleaned = {}
    Hash(hash).each do |key, value|
      cleaned[key.to_s] = value.to_s
    end
    self.images_alts = cleaned.to_json
  end

  def alt_for_image(attachment)
    return "" if attachment.nil? || attachment.blob_id.blank?

    images_alt_map[attachment.blob_id.to_s].to_s
  end

  def set_image_alt(attachment, alt)
    return unless attachment&.blob_id

    map = images_alt_map
    map[attachment.blob_id.to_s] = alt.to_s
    self.images_alt_map = map
  end

  def excerpt_from_body(words: 40)
    text = body_markdown.to_s
      .gsub(/```.*?```/m, " ")
      .gsub(/`[^`]+`/, " ")
      .gsub(/!\[[^\]]*\]\([^)]+\)/, " ")
      .gsub(/\[([^\]]+)\]\([^)]+\)/, '\1')
      .gsub(/[#>*_\-]+/, " ")
      .gsub(/\s+/, " ")
      .strip
    text.split(/\s+/).first(words).join(" ").presence
  end

  private

  def assign_generated_slug
    self.slug = self.class.unique_slug_from(title)
  end

  def normalize_slug_value
    normalized = self.class.normalize_slug(slug)
    self.slug = normalized
  end

  def apply_status_timestamps
    case status
    when "published"
      self.published_at ||= Time.current
    when "draft"
      # keep published_at if set (useful for later), no requirement
    when "scheduled"
      # published_at required via validation
    end
  end

  def render_body_html
    self.body_html = MarkdownRenderer.render(body_markdown)
  end

  def record_slug_history
    old_slug = slug_in_database
    return if old_slug.blank? || old_slug == slug

    slug_histories.find_or_create_by!(slug: old_slug)
  end

  def reclaim_slug_from_history
    SlugHistory.where(slug: slug).delete_all
  end

  def slug_must_not_be_reserved
    return if slug.blank?
    return unless self.class.reserved_slug?(slug)

    errors.add(:slug, "is reserved")
  end

  def slug_must_be_globally_unique
    return if slug.blank?
    return unless self.class.slug_taken?(slug, excluding_id: id)

    errors.add(:slug, "has already been taken")
  end

  def scheduled_requires_future_published_at
    return unless scheduled?

    if published_at.blank?
      errors.add(:published_at, "must be set for scheduled posts")
    elsif published_at <= Time.current
      errors.add(:published_at, "must be in the future for scheduled posts")
    end
  end

  def published_requires_published_at
    return unless published?
    return if published_at.present?

    errors.add(:published_at, "must be set for published posts")
  end

  def body_must_not_contain_frontmatter
    return if body_markdown.blank?
    return unless MarkdownUploader.contains_frontmatter?(body_markdown)

    errors.add(:body_markdown, "must not contain YAML frontmatter")
  end

  def sync_search_index
    Posts::SearchIndex.upsert(self)
  end

  def remove_search_index
    Posts::SearchIndex.delete(id)
  end

  def process_image_variants
    Images::Variants.process!(featured_image) if featured_image.attached?
    Images::Variants.process!(social_image) if social_image.attached?
    images.each { |image| Images::Variants.process!(image) } if images.attached?
  end

  def attached_images_must_be_jpeg_or_png
    validate_one_attachment_content_type(:featured_image, featured_image)
    validate_one_attachment_content_type(:social_image, social_image)
    return unless images.attached?

    images.each do |image|
      next if Images::Variants.allowed_content_type?(image.content_type)

      errors.add(:images, "must be a JPEG or PNG image")
      break
    end
  end

  def validate_one_attachment_content_type(attribute, attachment)
    return unless attachment.attached?
    return if Images::Variants.allowed_content_type?(attachment.content_type)

    errors.add(attribute, "must be a JPEG or PNG image")
  end
end
