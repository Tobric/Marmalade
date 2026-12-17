class TagsController < ApplicationController
  include LiquidRendering

  allow_unauthenticated_access

  def show
    tag = Tag.find_by_slug!(params[:slug])
    page = [ params[:page].to_i, 1 ].max
    return if liquid_not_modified?("tag", tag: tag)

    scope = tag.posts.publicly_visible.newest_first.with_attached_featured_image
    total = scope.count
    posts = scope.offset((page - 1) * HOME_PER_PAGE).limit(HOME_PER_PAGE).includes(:tags)

    render_liquid(
      "tag",
      check_freshness: false,
      tag: tag,
      posts: posts,
      pagination: PaginationDrop.new(
        page: page,
        per_page: HOME_PER_PAGE,
        total: total,
        base_path: tag_path(tag.slug)
      ),
      page: {
        title: "#{tag.name} — #{site_settings.name}",
        meta_description: tag.description.presence || "Posts tagged #{tag.name}",
        canonical_url: tag_url(tag.slug),
        is_tag: true,
        schema_type: "CollectionPage",
        body_class: "archive tag"
      }
    )
  rescue ActiveRecord::RecordNotFound
    render_liquid_not_found
  end
end
