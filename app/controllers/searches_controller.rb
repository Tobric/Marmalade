class SearchesController < ApplicationController
  include LiquidRendering

  allow_unauthenticated_access

  def show
    query = params[:q].to_s.strip
    page = [ params[:page].to_i, 1 ].max
    return if liquid_not_modified?("search")

    posts = []
    total = 0

    if query.present?
      # SearchIndex tokenizes/sanitizes user input before FTS MATCH binds.
      total = Posts::SearchIndex.count(query)
      offset = (page - 1) * HOME_PER_PAGE
      posts = Posts::SearchIndex.search(query, limit: HOME_PER_PAGE, offset: offset)
    end

    render_liquid(
      "search",
      check_freshness: false,
      posts: posts,
      pagination: PaginationDrop.new(
        page: page,
        per_page: HOME_PER_PAGE,
        total: total,
        base_path: search_path(q: query)
      ),
      page: {
        title: query.present? ? "Search: #{query} — #{site_settings.name}" : "Search — #{site_settings.name}",
        meta_description: "Search results",
        canonical_url: search_url(q: query.presence),
        is_search: true,
        search_query: query,
        schema_type: "SearchResultsPage",
        robots: "noindex,follow",
        body_class: "search"
      }
    )
  end
end
