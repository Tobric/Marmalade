class ThemeAssetsController < ApplicationController
  allow_unauthenticated_access
  # Theme JS is loaded via <script src>; Rails' same-origin check rejects that
  # for text/javascript responses unless forgery protection is skipped.
  skip_forgery_protection

  CONTENT_TYPES = {
    ".css" => "text/css; charset=utf-8",
    ".js" => "text/javascript; charset=utf-8",
    ".svg" => "image/svg+xml",
    ".png" => "image/png",
    ".jpg" => "image/jpeg",
    ".jpeg" => "image/jpeg",
    ".gif" => "image/gif",
    ".webp" => "image/webp",
    ".woff" => "font/woff",
    ".woff2" => "font/woff2"
  }.freeze

  def show
    relative = params[:path].to_s
    raise ActiveRecord::RecordNotFound if relative.blank? || relative.include?("..")

    theme = Theme.active
    path = theme.asset_path(relative)
    raise ActiveRecord::RecordNotFound unless path&.file?

    real = path.realpath
    root = theme.absolute_root.join("assets").realpath
    raise ActiveRecord::RecordNotFound unless real.to_s.start_with?(root.to_s)

    mtime = real.mtime
    etag = %(W/"theme-#{theme.key}-#{mtime.to_i}-#{real.size}")
    if fresh_when(etag: etag, last_modified: mtime, public: true)
      return
    end

    expires_in 1.week, public: true
    send_file real, type: CONTENT_TYPES[real.extname.downcase] || "application/octet-stream", disposition: "inline"
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end
end
