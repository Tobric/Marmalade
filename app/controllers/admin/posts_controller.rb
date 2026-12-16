module Admin
  class PostsController < BaseController
    before_action :set_post, only: %i[show edit update destroy]

    def index
      @posts = Post.newest_first
    end

    def show
      redirect_to edit_admin_post_path(@post)
    end

    def new
      @post = Post.new(status: "draft")
    end

    def create
      @post = Post.new
      apply_post_attributes!(@post)

      if @post.save
        redirect_to admin_posts_path, notice: "Post created."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      apply_post_attributes!(@post)

      if @post.save
        redirect_to edit_admin_post_path(@post), notice: "Post saved."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @post.destroy!
      redirect_to admin_posts_path, notice: "Post deleted."
    end

    private

    def set_post
      @post = Post.find(params[:id])
    end

    def post_params
      params.require(:post).permit(
        :title, :slug, :body_markdown, :status,
        :seo_title, :seo_description, :canonical_url,
        :exclude_from_sitemap, :featured_image, :featured_image_alt,
        :social_image, :social_image_alt, images: []
      )
    end

    def apply_post_attributes!(post)
      post.assign_attributes(post_params)
      apply_published_date!(post)
      apply_slug_strategy!(post)
      apply_image_removals!(post)
      apply_images_alts!(post)
    end

    # Date-only UI: store midnight in the app zone, or keep existing time-of-day
    # when the chosen calendar date is unchanged.
    def apply_published_date!(post)
      raw = params.dig(:post, :published_at).to_s.strip

      if raw.blank?
        post.published_at = nil
        return
      end

      date =
        begin
          Date.iso8601(raw)
        rescue ArgumentError
          nil
        end
      return unless date

      previous = post.published_at
      if previous && previous.in_time_zone.to_date == date
        post.published_at = previous
      else
        post.published_at = Time.zone.local(date.year, date.month, date.day)
      end
    end

    # Blank slug → auto-generate with suffix. Custom slug → validate as-is (clear error on collision).
    def apply_slug_strategy!(post)
      submitted = params.dig(:post, :slug).to_s.strip

      if submitted.blank?
        post.slug = Post.unique_slug_from(post.title.presence || "post", excluding_id: post.id)
      else
        post.slug = submitted
      end
    end

    def apply_image_removals!(post)
      if ActiveModel::Type::Boolean.new.cast(params.dig(:post, :remove_featured_image))
        post.featured_image.purge_later if post.featured_image.attached?
      end

      if ActiveModel::Type::Boolean.new.cast(params.dig(:post, :remove_social_image))
        post.social_image.purge_later if post.social_image.attached?
      end
    end

    # Per-attachment alt texts for has_many :images, keyed by blob id.
    def apply_images_alts!(post)
      raw = params.dig(:post, :images_alts)
      return if raw.blank?

      hash = raw.respond_to?(:to_unsafe_h) ? raw.to_unsafe_h : raw
      map = post.images_alt_map
      hash.each do |blob_id, alt|
        map[blob_id.to_s] = alt.to_s
      end
      post.images_alt_map = map
    end
  end
end
