module ThemeHelper
  def theme_asset_path(relative_path)
    theme_asset_url(relative_path)
  end

  def theme_asset_url(relative_path)
    path = relative_path.to_s.delete_prefix("/")
    "/theme-assets/#{path}"
  end
end
