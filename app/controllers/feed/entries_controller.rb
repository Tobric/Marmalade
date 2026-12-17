module Feed
  class EntriesController < ApplicationController
    include LiquidRendering

    allow_unauthenticated_access

    def index
      offset = [ params[:offset].to_i, 0 ].max
      per_page = params[:per_page].presence&.to_i || FEED_PER_PAGE
      per_page = FEED_PER_PAGE if per_page < 1 || per_page > 20

      scope = Post.publicly_visible.newest_first.with_attached_featured_image
      total = scope.count
      posts = scope.offset(offset).limit(per_page).includes(:tags)

      theme = active_theme
      renderer = Themes::Renderer.new(theme: theme)
      site_drop = SiteDrop.new(site_settings, view_context: view_context)
      theme_drop = ThemeDrop.new(theme)
      page_drop = RequestDrop.new("is_home" => true, "body_class" => "home")
      comments_drop = CommentsDrop.new(enabled: site_settings.comments_enabled?)

      fragments = posts.map { |post|
        renderer.render_partial(
          "entry",
          assigns: {
            "site" => site_drop,
            "theme" => theme_drop,
            "page" => page_drop,
            "post" => PostDrop.new(post, view_context: view_context, settings: site_settings, theme: theme, singular: false),
            "singular" => false,
            "comments" => comments_drop
          }
        )
      }

      next_offset = offset + posts.size
      render json: {
        html: fragments.join,
        next_offset: next_offset,
        has_more: next_offset < total
      }
    end
  end
end
