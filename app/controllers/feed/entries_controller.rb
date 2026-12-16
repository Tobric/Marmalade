module Feed
  class EntriesController < ApplicationController
    include LiquidRendering

    allow_unauthenticated_access

    def index
      offset = [ params[:offset].to_i, 0 ].max
      per_page = params[:per_page].presence&.to_i || FEED_PER_PAGE
      per_page = FEED_PER_PAGE if per_page < 1 || per_page > 20

      scope = Post.publicly_visible.newest_first
      total = scope.count
      posts = scope.offset(offset).limit(per_page)

      theme = active_theme
      fragments = posts.map { |post|
        Themes::Renderer.render_partial(
          "entry",
          assigns: {
            "site" => SiteDrop.new(site_settings, view_context: view_context),
            "theme" => ThemeDrop.new(theme),
            "page" => RequestDrop.new("is_home" => true, "body_class" => "home"),
            "post" => PostDrop.new(post, view_context: view_context, settings: site_settings, theme: theme, singular: false),
            "singular" => false,
            "comments" => CommentsDrop.new(enabled: site_settings.comments_enabled?)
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
