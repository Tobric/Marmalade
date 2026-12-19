class HomeController < ApplicationController
  include LiquidRendering

  allow_unauthenticated_access

  def index
    page = [ params[:page].to_i, 1 ].max
    return if liquid_not_modified?("home")

    scope = Post.publicly_visible.newest_first.with_attached_featured_image
    total = scope.count
    posts = scope.offset((page - 1) * HOME_PER_PAGE).limit(HOME_PER_PAGE).includes(:tags)
    shown_through = ((page - 1) * HOME_PER_PAGE) + posts.size

    render_liquid(
      "home",
      check_freshness: false,
      posts: posts,
      pagination: PaginationDrop.new(
        page: page,
        per_page: HOME_PER_PAGE,
        total: total,
        base_path: root_path
      ),
      page: {
        title: site_settings.document_title_for_home,
        meta_description: site_settings.effective_meta_description,
        canonical_url: root_url,
        og_title: site_settings.document_title_for_home,
        og_description: site_settings.effective_meta_description,
        og_image: site_settings.profile_image_url(view_context),
        og_type: "website",
        og_url: root_url,
        is_home: true,
        schema_type: site_settings.homepage_schema_type,
        body_class: "home blog"
      },
      feed: {
        "url" => feed_entries_path,
        "offset" => shown_through,
        "per_page" => FEED_PER_PAGE,
        "has_more" => shown_through < total
      }
    )
  end
end
