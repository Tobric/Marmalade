class PostDrop < Liquid::Drop
  def initialize(post, view_context:, settings:, singular: false, theme: nil)
    @post = post
    @view = view_context
    @settings = settings
    @theme = theme || Theme.active
    @singular = singular
  end

  def id
    @post.id
  end

  def title
    @post.title
  end

  def url
    @view.post_path(@post.slug)
  end

  def absolute_url
    @view.post_url(@post.slug)
  end

  # Admin edit path when a signed-in session is present; nil for anonymous visitors.
  # Themes decide placement (default: under the date on singular posts).
  def edit_url
    return nil unless Current.user

    @view.edit_admin_post_path(@post)
  end

  def content
    @post.body_html.to_s
  end

  def summary
    word_limit = Integer(@theme.setting("excerpt_word_limit") || 150)
    result = Themes::Summary.call(@post.body_html, word_limit: word_limit)
    {
      "html" => result.html,
      "has_more" => result.has_more
    }
  end

  def published_at
    (@post.published_at || @post.created_at)&.strftime("%-d %B %Y")
  end

  def published_at_iso
    (@post.published_at || @post.created_at)&.iso8601
  end

  def updated_at_iso
    @post.updated_at&.iso8601
  end

  def featured_image
    return nil unless @post.featured_image.attached?

    ImageDrop.new(@post.featured_image, view_context: @view, alt: @post.effective_featured_image_alt)
  end

  def social_image
    return nil unless @post.social_image.attached?

    ImageDrop.new(@post.social_image, view_context: @view, alt: @post.effective_social_image_alt)
  end

  def images
    return [] unless @post.images.attached?

    @post.images.map { |image|
      ImageDrop.new(image, view_context: @view, alt: @post.alt_for_image(image))
    }
  end

  def seo
    {
      "title" => @post.effective_seo_title,
      "description" => @post.effective_seo_description,
      "canonical_url" => @post.effective_canonical_url(@view.post_url(@post.slug)),
      "og_image" => @post.effective_og_image_url(@view)
    }
  end

  def comments_count
    @post.comments.approved.count
  end

  def comments_enabled
    @settings.comments_enabled?
  end

  def previous
    neighbor_drop(older_neighbor)
  end

  def next
    neighbor_drop(newer_neighbor)
  end

  def tags
    @post.tags.map { |tag| TagDrop.new(tag, view_context: @view) }
  end

  def singular?
    @singular
  end

  private

  def stamp
    @post.published_at || @post.created_at
  end

  def older_neighbor
    Post.publicly_visible
      .where(
        "(COALESCE(published_at, created_at) < ?) OR (COALESCE(published_at, created_at) = ? AND id < ?)",
        stamp, stamp, @post.id
      )
      .order(Arel.sql("COALESCE(published_at, created_at) DESC"), id: :desc)
      .first
  end

  def newer_neighbor
    Post.publicly_visible
      .where(
        "(COALESCE(published_at, created_at) > ?) OR (COALESCE(published_at, created_at) = ? AND id > ?)",
        stamp, stamp, @post.id
      )
      .order(Arel.sql("COALESCE(published_at, created_at) ASC"), id: :asc)
      .first
  end

  def neighbor_drop(neighbor)
    return nil unless neighbor

    {
      "title" => neighbor.title,
      "url" => @view.post_path(neighbor.slug)
    }
  end
end
