class SlugHistory < ApplicationRecord
  belongs_to :post

  validates :slug, presence: true, uniqueness: { case_sensitive: false }
  validates :slug, format: { with: Post::SLUG_FORMAT }, allow_blank: true
end
