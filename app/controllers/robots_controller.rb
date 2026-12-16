class RobotsController < ApplicationController
  allow_unauthenticated_access

  def show
    @settings = SiteSetting.current
    render plain: robots_body, content_type: "text/plain"
  end

  private

  def robots_body
    lines = [
      "User-agent: *",
      "Allow: /",
      ""
    ]

    if @settings.sitemap_enabled?
      lines << "Sitemap: #{sitemap_url(format: :xml)}"
      lines << ""
    end

    lines.join("\n")
  end
end
