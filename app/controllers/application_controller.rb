class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # When Site URL / MARMALADE_SITE_URL is set, absolute *_url helpers use that host
  # (canonical, og:url, sitemap, robots, feed, share). Blank keeps the request host.
  def default_url_options
    @default_url_options ||= SiteSetting.public_url_options
  end
end

