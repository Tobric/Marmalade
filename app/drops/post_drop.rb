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
    @summary ||= begin
      word_limit = Integer(@theme.setting("excerpt_word_limit") || 150)
      if @post.excerpt_matches_word_limit?(word_limit)
        {
          "html" => @post.excerpt_html.to_s,
          "has_more" => !!@post.excerpt_has_more
        }
      else
        result = Themes::Summary.call(@post.body_html, word_limit: word_limit)
        {
          "html" => result.html,
          "has_more" => result.has_more
        }
      end
    end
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
    @previous ||= neighbor_drop(older_neighbor)
  end

  def next
    @next ||= neighbor_drop(newer_neighbor)
  end

  def tags
    @post.tags.map { |tag| TagDrop.new(tag, view_context: @view) }
  end

  def singular?
    @singular
  end

  private

  def stamp
    @post.sort_at || @post.published_at || @post.created_at
  end

  def older_neighbor
    Post.publicly_visible
      .where(
        "(sort_at < ?) OR (sort_at = ? AND id < ?)",
        stamp, stamp, @post.id
      )
      .order(sort_at: :desc, id: :desc)
      .first
  end

  def newer_neighbor
    Post.publicly_visible
      .where(
        "(sort_at > ?) OR (sort_at = ? AND id > ?)",
        stamp, stamp, @post.id
      )
      .order(sort_at: :asc, id: :asc)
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
