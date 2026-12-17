class Post < ApplicationRecord
  include SlugNormalizable

  IMAGE_CONTENT_TYPES = Images::Variants::ALLOWED_CONTENT_TYPES

  has_rich_text :body

  has_many :slug_histories, dependent: :destroy
  has_many :post_tags, dependent: :destroy
  has_many :tags, through: :post_tags
  has_many :comments, dependent: :destroy
  has_one_attached :featured_image
  has_one_attached :social_image

  # Only process variants for blobs newly attached on this save — not every update.
  # Queue in after_save (blobs have ids); enqueue after_commit so work is outside the TX.
  after_save :queue_changed_image_variants
  after_commit :enqueue_queued_image_variants, on: %i[create update]
  after_create :sync_sort_at_after_create

  enum :status, {
    draft: "draft",
    published: "published",
    scheduled: "scheduled"
  }, validate: true

  before_validation :assign_generated_slug, on: :create, if: -> { slug.blank? }
  before_validation :normalize_slug_value, if: -> { slug.present? && will_save_change_to_slug? }
  before_validation :apply_status_timestamps
  before_validation :assign_sort_at
  before_save :sync_body_html_from_rich_text, if: :should_sync_body_html?
  before_save :sync_excerpt_from_body_html, if: :should_sync_excerpt?
  before_update :record_slug_history, if: :will_save_change_to_slug?
  after_save :reclaim_slug_from_history
  after_save :sync_search_index, if: :should_sync_search_index?
  after_destroy :remove_search_index

  validates :title, presence: true
  validates :slug, presence: true, uniqueness: { case_sensitive: false }
  validates :slug, format: { with: SLUG_FORMAT, message: "must be lowercase letters, numbers, and hyphens" }, allow_blank: true
  validate :slug_must_not_be_reserved
  validate :slug_must_be_globally_unique
  validate :scheduled_requires_future_published_at
  validate :published_requires_published_at
  validate :attached_images_must_be_jpeg_or_png

  scope :newest_first, -> {
    order(sort_at: :desc, id: :desc)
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

  # Prefer denormalized HTML on the public read path; avoid ActionText loads.
  def body_plain_text
    ActionView::Base.full_sanitizer.sanitize(body_html.to_s).to_s
  end

  def excerpt_from_body(words: 40)
    text = body_plain_text.gsub(/\s+/, " ").strip
    text.split(/\s+/).first(words).join(" ").presence
  end

  # Recompute persisted list excerpts (e.g. after theme excerpt_word_limit changes).
  def self.refresh_excerpts!(word_limit:)
    limit = Integer(word_limit)
    find_each { |post| post.write_excerpt_columns!(limit) }
  end

  def write_excerpt_columns!(word_limit)
    result = Themes::Summary.call(body_html, word_limit: word_limit)
    update_columns(
      excerpt_html: result.html.to_s,
      excerpt_has_more: result.has_more,
      excerpt_word_limit: Integer(word_limit)
    )
  end

  def excerpt_matches_word_limit?(word_limit)
    excerpt_word_limit.present? && excerpt_word_limit.to_i == Integer(word_limit)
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

  # Matches COALESCE(published_at, created_at) for index-friendly ORDER BY.
  def assign_sort_at
    self.sort_at = published_at || created_at || Time.current
  end

  def sync_sort_at_after_create
    desired = published_at || created_at
    return if desired.blank? || sort_at == desired

    update_column(:sort_at, desired)
  end

  def should_sync_body_html?
    return true if new_record?
    return true if will_save_change_to_body_html?

    rt = rich_text_body
    rt&.new_record? || rt&.changed?
  end

  def sync_body_html_from_rich_text
    self.body_html = body.present? ? body.to_s : ""
  end

  def should_sync_excerpt?
    return true if new_record?
    return true if will_save_change_to_body_html?
    return true if excerpt_word_limit.nil?

    false
  end

  def sync_excerpt_from_body_html
    limit = excerpt_word_limit_for_sync
    result = Themes::Summary.call(body_html, word_limit: limit)
    self.excerpt_html = result.html.to_s
    self.excerpt_has_more = result.has_more
    self.excerpt_word_limit = limit
  end

  def excerpt_word_limit_for_sync
    Integer(Theme.active.setting("excerpt_word_limit") || 150)
  rescue ArgumentError, TypeError
    150
  end

  def should_sync_search_index?
    saved_change_to_title? ||
      saved_change_to_body_html? ||
      saved_change_to_status? ||
      saved_change_to_published_at? ||
      previously_new_record?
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

  def sync_search_index
    Posts::SearchIndex.upsert(self)
  end

  def remove_search_index
    Posts::SearchIndex.delete(id)
  end

  def queue_changed_image_variants
    @variant_blob_ids_to_process = []

    case attachment_changes["featured_image"]
    when ActiveStorage::Attached::Changes::CreateOne
      blob = featured_image.blob
      @variant_blob_ids_to_process << blob.id if blob&.id
    end

    case attachment_changes["social_image"]
    when ActiveStorage::Attached::Changes::CreateOne
      blob = social_image.blob
      @variant_blob_ids_to_process << blob.id if blob&.id
    end
  end

  def enqueue_queued_image_variants
    Array(@variant_blob_ids_to_process).uniq.each do |blob_id|
      VariantsProcessJob.perform_later(blob_id: blob_id)
    end
  ensure
    @variant_blob_ids_to_process = nil
  end

  def attached_images_must_be_jpeg_or_png
    validate_one_attachment_content_type(:featured_image, featured_image)
    validate_one_attachment_content_type(:social_image, social_image)
  end

  def validate_one_attachment_content_type(attribute, attachment)
    return unless attachment.attached?
    return if Images::Variants.allowed_content_type?(attachment.content_type)

    errors.add(attribute, "must be a JPEG or PNG image")
  end
end
