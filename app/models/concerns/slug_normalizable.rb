module SlugNormalizable
  extend ActiveSupport::Concern

  # Flat public path segments the platform owns (and a few auth/system paths).
  RESERVED_SLUGS = %w[
    admin
    feed
    sitemap
    robots
    search
    random
    uploads
    tags
    tag
    theme
    themes
    theme-assets
    session
    sessions
    passwords
    password
    login
    logout
    up
    assets
    rails
    cable
    posts
    post
  ].freeze

  SLUG_FORMAT = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/

  class_methods do
    def normalize_slug(value)
      value.to_s
        .unicode_normalize(:nfc)
        .downcase
        .gsub(/[^a-z0-9]+/, "-")
        .gsub(/\A-+|-+\z/, "")
        .presence
    end

    def reserved_slug?(slug)
      RESERVED_SLUGS.include?(slug.to_s)
    end

    def slug_taken?(slug, excluding_id: nil)
      posts = Post.where(slug: slug)
      posts = posts.where.not(id: excluding_id) if excluding_id
      return true if posts.exists?

      histories = SlugHistory.where(slug: slug)
      histories = histories.where.not(post_id: excluding_id) if excluding_id
      histories.exists?
    end

    # Auto-suffix on collision for generated slugs (hello → hello-2).
    def unique_slug_from(source, excluding_id: nil)
      base = normalize_slug(source)
      raise ArgumentError, "could not derive a slug" if base.blank?

      candidate = base
      n = 2
      while reserved_slug?(candidate) || slug_taken?(candidate, excluding_id: excluding_id)
        candidate = "#{base}-#{n}"
        n += 1
      end
      candidate
    end
  end
end
