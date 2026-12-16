module Themes
  # Versioned Liquid drop surface for themes. Bump when breaking drop shapes.
  module Api
    VERSION = 1

    PLATFORM_TEMPLATES = %w[layout home post tag search 404].freeze
    DEFAULT_PARTIALS = %w[
      header sidebar footer entry entry-summary entry-content entry-meta
      pagination post-nav comments search-form share-links newsletter
    ].freeze

  end
end
