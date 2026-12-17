class FeedsController < ApplicationController
  allow_unauthenticated_access

  def show
    @settings = SiteSetting.current
    @posts = Post.publicly_visible.newest_first.with_attached_social_image.with_attached_featured_image.limit(50)

    respond_to do |format|
      format.atom { render layout: false }
      format.xml { render :show, formats: [ :atom ], layout: false }
      format.any { redirect_to feed_url(format: :atom), status: :moved_permanently }
    end
  end
end
