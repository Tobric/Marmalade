module ThemeHelper
  def theme_asset_path(relative_path)
    theme_asset_url(relative_path)
  end

  def theme_asset_url(relative_path)
    path = relative_path.to_s.delete_prefix("/")
    url = "/theme-assets/#{path}"
    file = Theme.active&.asset_path(path)
    return url unless file&.file?

    "#{url}?v=#{file.mtime.to_i}"
  rescue StandardError
    "/theme-assets/#{relative_path.to_s.delete_prefix("/")}"
  end
end
