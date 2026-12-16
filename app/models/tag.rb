class Tag < ApplicationRecord
  has_many :post_tags, dependent: :destroy
  has_many :posts, through: :post_tags

  before_validation :normalize_slug_value, if: -> { slug.present? || name.present? }

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: { case_sensitive: false }
  validates :slug, format: { with: SlugNormalizable::SLUG_FORMAT, message: "must be lowercase letters, numbers, and hyphens" }, allow_blank: true

  def self.find_by_slug!(slug)
    find_by!(slug: slug)
  end

  private

  def normalize_slug_value
    base = slug.presence || name
    self.slug = Post.normalize_slug(base)
  end
end
