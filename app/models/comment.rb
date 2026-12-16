class Comment < ApplicationRecord
  RATE_LIMIT = 5
  RATE_WINDOW = 1.hour
  MAX_BODY_LENGTH = 5_000
  MAX_NAME_LENGTH = 80

  belongs_to :post

  enum :status, {
    pending: "pending",
    approved: "approved",
    rejected: "rejected"
  }, validate: true

  before_validation :normalize_fields

  validates :author_name, presence: true, length: { maximum: MAX_NAME_LENGTH }
  validates :body, presence: true, length: { maximum: MAX_BODY_LENGTH }
  validates :author_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validate :post_must_allow_comments

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  scope :oldest_first, -> { order(created_at: :asc, id: :asc) }
  scope :moderation_queue, -> { pending.newest_first }

  attr_accessor :website # honeypot — must stay blank

  def self.rate_limited?(ip_address)
    return false if ip_address.blank?

    where(ip_address: ip_address).where("created_at >= ?", RATE_WINDOW.ago).count >= RATE_LIMIT
  end

  def self.spammy_honeypot?(website)
    website.to_s.strip.present?
  end

  def assign_initial_status!(approval_required:)
    self.status = approval_required ? :pending : :approved
  end

  private

  def normalize_fields
    self.author_name = author_name.to_s.strip.presence
    self.author_email = author_email.to_s.strip.downcase.presence
    self.body = body.to_s.strip.presence
  end

  def post_must_allow_comments
    return if post.blank?
    return if SiteSetting.current.comments_enabled? && post.publicly_visible?

    errors.add(:base, "Comments are closed for this post")
  end
end
