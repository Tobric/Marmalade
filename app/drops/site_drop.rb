class SiteDrop < Liquid::Drop
  def initialize(settings, view_context:)
    @settings = settings
    @view = view_context
  end

  def name
    @settings.name
  end

  # Document title (falls back to brand name when blank). Branding uses #name.
  def title
    @settings.effective_title
  end

  def description
    @settings.description.to_s
  end


  def url
    @view.root_url
  end

  def copyright_year
    Time.current.year
  end

  def profile_image
    return nil unless @settings.profile_image.attached?

    ImageDrop.new(@settings.profile_image, view_context: @view, alt: profile_image_alt)
  end

  def profile_image_url
    profile_image&.url.to_s
  end

  def profile_image_alt
    @settings.effective_profile_image_alt
  end

  def menu
    @settings.menu
  end

  def header_scripts
    @settings.header_scripts.to_s
  end

  def comments_enabled
    @settings.comments_enabled?
  end

  def sitemap_enabled
    @settings.sitemap_enabled?
  end

  def newsletter
    NewsletterDrop.new(@settings, view_context: @view)
  end

  def feed_url
    @view.feed_url(format: :atom)
  end


  def sitemap_url
    return nil unless @settings.sitemap_enabled?

    @view.sitemap_url(format: :xml)
  end

  def assets
    {
      "css" => @view.theme_asset_path("theme.css"),
      "js" => @view.theme_asset_path("theme.js"),
      "infinite_scroll" => @view.theme_asset_path("infinite-scroll.js"),
      "turbo" => turbo_asset_path,
      "icons" => {
        "facebook" => @view.theme_asset_path("icons/facebook.svg"),
        "x" => @view.theme_asset_path("icons/x.svg"),
        "linkedin" => @view.theme_asset_path("icons/linkedin.svg")
      }
    }
  end

  private

  def turbo_asset_path
    return nil unless @settings.comments_enabled?
    return @view.asset_path("turbo.min.js") if @view.respond_to?(:asset_path)

    "/assets/turbo.min.js"
  end
end

