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
      permitted = params.require(:post).permit(
        :title, :slug, :body, :status,
        :seo_title, :seo_description, :canonical_url,
        :exclude_from_sitemap, :featured_image, :featured_image_alt,
        :social_image, :social_image_alt
      )
      scrub_blank_image_uploads!(permitted)
      permitted
    end

    # Blank file inputs must not clear an existing featured/social image.
    def scrub_blank_image_uploads!(permitted)
      %i[featured_image social_image].each do |key|
        permitted.delete(key) if permitted[key].blank?
      end
    end

    def apply_post_attributes!(post)
      post.assign_attributes(post_params)
      apply_published_date!(post)
      apply_slug_strategy!(post)
      apply_image_removals!(post)
    end

    # Publish date (and time when scheduled) in the app timezone.
    # Non-scheduled: date-only UI — midnight for a new date, or keep existing
    # time-of-day when the calendar date is unchanged.
    # Scheduled: date + optional time field; blank time keeps prior time-of-day
    # or defaults to 09:00.
    def apply_published_date!(post)
      raw_date = params.dig(:post, :published_at).to_s.strip

      if raw_date.blank?
        post.published_at = nil
        return
      end

      date =
        begin
          Date.iso8601(raw_date)
        rescue ArgumentError
          nil
        end
      return unless date

      previous = post.published_at

      if post.scheduled?
        hour, min = parse_published_time(params.dig(:post, :published_at_time))
        if hour.nil?
          if previous
            local = previous.in_time_zone
            hour = local.hour
            min = local.min
          else
            hour = 9
            min = 0
          end
        end
        post.published_at = Time.zone.local(date.year, date.month, date.day, hour, min)
      elsif previous && previous.in_time_zone.to_date == date
        post.published_at = previous
      else
        post.published_at = Time.zone.local(date.year, date.month, date.day)
      end
    end

    def parse_published_time(raw)
      value = raw.to_s.strip
      return nil if value.blank?

      match = value.match(/\A(\d{1,2}):(\d{2})(?::(\d{2}))?\z/)
      return nil unless match

      hour = match[1].to_i
      min = match[2].to_i
      return nil unless hour.between?(0, 23) && min.between?(0, 59)

      [ hour, min ]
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

  end
end
