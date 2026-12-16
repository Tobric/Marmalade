class SitemapsController < ApplicationController
  allow_unauthenticated_access

  def show
    settings = SiteSetting.current
    unless settings.sitemap_enabled?
      head :not_found
      return
    end

    @settings = settings
    @posts = Post.in_sitemap.newest_first
    render layout: false
  end
end
