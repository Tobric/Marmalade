module LiquidRendering
  extend ActiveSupport::Concern

  HOME_PER_PAGE = 5
  FEED_PER_PAGE = 3

  private

  def site_settings
    @site_settings ||= SiteSetting.current
  end

  def active_theme
    @active_theme ||= Theme.active
  end

  # Cheap freshness probe for list routes: run before count/post load so 304s
  # skip pagination SQL and Active Storage preloads on SiteSetting.
  def liquid_not_modified?(template_name, **assigns)
    signed_in = authenticated?
    fresh_when(
      etag: liquid_etag(template_name, signed_in: signed_in, assigns: assigns),
      last_modified: liquid_last_modified(assigns),
      public: !signed_in
    )
  end

  def render_liquid(template_name, status: :ok, check_freshness: true, **assigns)
    # Resume session on public pages so drops like post.edit_url can gate on Current.user.
    # Authenticated HTML must not be publicly cacheable (edit link differs by session).
    signed_in = authenticated?
    if status == :ok && check_freshness && fresh_when(
      etag: liquid_etag(template_name, signed_in: signed_in, assigns: assigns),
      last_modified: liquid_last_modified(assigns),
      public: !signed_in
    )
      return
    end

    html = Themes::Renderer.render(
      template_name,
      assigns: liquid_assigns(assigns),
      theme: active_theme
    )
    render html: html.html_safe, layout: false, status: status
  rescue Themes::Renderer::RenderError, Liquid::Error => e
    Rails.logger.error("[themes] #{e.class}: #{e.message}")
    Themes::RenderDiagnostics.record!(e, template: template_name, path: request.fullpath)
    if template_name.to_s != "404"
      render_liquid_not_found
    else
      render plain: "Theme error", status: :internal_server_error
    end
  end

  def liquid_etag(template_name, signed_in:, assigns:)
    post = assigns[:post] || assigns["post"]
    tag = assigns[:tag] || assigns["tag"]
    stamps = liquid_cache_stamps
    [
      template_name,
      request.fullpath,
      stamps[:site_updated_at],
      stamps[:theme_updated_at],
      stamps[:theme_assets_mtime],
      signed_in,
      post&.cache_key_with_version,
      tag&.cache_key_with_version,
      stamps[:posts_updated_at]
    ]
  end

  def liquid_last_modified(assigns)
    post = assigns[:post] || assigns["post"]
    stamps = liquid_cache_stamps
    [
      stamps[:site_updated_at],
      stamps[:theme_updated_at],
      stamps[:theme_assets_mtime],
      post&.updated_at,
      stamps[:posts_updated_at]
    ].compact.max
  end

  # Single MAX(updated_at) + thin site stamp (no Active Storage) + one theme load.
  def liquid_cache_stamps
    @liquid_cache_stamps ||= {
      site_updated_at: site_updated_at_for_cache,
      theme_updated_at: active_theme.updated_at,
      theme_assets_mtime: theme_assets_mtime_for_cache,
      posts_updated_at: Post.publicly_visible.maximum(:updated_at)
    }
  end

  def theme_assets_mtime_for_cache
    theme = active_theme
    %w[theme.css theme.js infinite-scroll.js].filter_map { |name|
      path = theme.asset_path(name)
      path.mtime if path&.file?
    }.max
  end

  def site_updated_at_for_cache
    return @site_settings.updated_at if defined?(@site_settings) && @site_settings

    SiteSetting.order(:id).limit(1).pick(:updated_at)
  end

  def liquid_assigns(extra)
    extra = extra.dup
    post_record = extra.delete(:post) || extra.delete("post")
    comments_assign = extra.delete(:comments) || extra.delete("comments")
    theme = active_theme
    page_attrs = (extra.delete(:page) || extra.delete("page") || {}).stringify_keys
    page_attrs["json_ld"] ||= Seo::JsonLd.new(
      settings: site_settings,
      view: view_context,
      page: page_attrs,
      post: post_record
    ).to_json

    {
      "site" => SiteDrop.new(site_settings, view_context: view_context),
      "theme" => ThemeDrop.new(theme),
      "page" => RequestDrop.new(page_attrs),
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
