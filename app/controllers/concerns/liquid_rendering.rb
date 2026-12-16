module LiquidRendering
  extend ActiveSupport::Concern

  HOME_PER_PAGE = 5
  FEED_PER_PAGE = 3

  private

  def site_settings
    @site_settings ||= SiteSetting.current
  end

  def active_theme
    @active_theme ||= begin
      Theme.ensure_bundled!
      Theme.active
    end
  end

  def render_liquid(template_name, status: :ok, **assigns)
    Theme.ensure_bundled!
    # Resume session on public pages so drops like post.edit_url can gate on Current.user.
    # Authenticated HTML must not be publicly cacheable (edit link differs by session).
    signed_in = authenticated?
    html = Themes::Renderer.render(template_name, assigns: liquid_assigns(assigns))
    return if status == :ok && fresh_when(
      etag: [ template_name, site_settings.updated_at, active_theme.updated_at, signed_in, html ],
      public: !signed_in
    )

    render html: html.html_safe, layout: false, status: status
  rescue Themes::Renderer::RenderError, Liquid::Error => e
    Rails.logger.error("[themes] #{e.class}: #{e.message}")
    if template_name.to_s != "404"
      render_liquid_not_found
    else
      render plain: "Theme error", status: :internal_server_error
    end
  end

  def liquid_assigns(extra)
    extra = extra.dup
    post_record = extra.delete(:post) || extra.delete("post")
    comments_assign = extra.delete(:comments) || extra.delete("comments")
    theme = active_theme

    {
      "site" => SiteDrop.new(site_settings, view_context: view_context),
      "theme" => ThemeDrop.new(theme),
      "page" => RequestDrop.new(extra.delete(:page) || extra.delete("page") || {}),
      "posts" => Array(extra.delete(:posts) || extra.delete("posts")).map { |post|
        PostDrop.new(post, view_context: view_context, settings: site_settings, theme: theme, singular: false)
      },
      "post" => post_record && PostDrop.new(post_record, view_context: view_context, settings: site_settings, theme: theme, singular: true),
      "pagination" => extra.delete(:pagination) || extra.delete("pagination"),
      "tag" => (tag = extra.delete(:tag) || extra.delete("tag")) && TagDrop.new(tag, view_context: view_context),
      "tags" => Array(extra.delete(:tags) || extra.delete("tags")).map { |t| TagDrop.new(t, view_context: view_context) },
      "comments" => comments_assign || comments_drop_for(post_record),
      "api_version" => Themes::Api::VERSION
    }.merge(extra.stringify_keys)
  end

  def comments_drop_for(post)
    enabled = site_settings.comments_enabled?
    CommentsDrop.new(
      enabled: enabled,
      frame_url: (enabled && post) ? post_comments_path(post.slug) : nil,
      comments: (enabled && post) ? post.comments.approved.oldest_first : []
    )
  end

  def render_liquid_not_found
    render_liquid(
      "404",
      status: :not_found,
      page: {
        title: "Not Found — #{site_settings.name}",
        meta_description: "Page not found",
        canonical_url: request.original_url,
        is_404: true,
        schema_type: "WebPage",
        body_class: "error404"
      }
    )
  end
end
