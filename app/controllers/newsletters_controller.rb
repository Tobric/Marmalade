class NewslettersController < ApplicationController
  allow_unauthenticated_access

  # Liquid pages use public etag caching, so session CSRF cannot be embedded in the theme form.
  # Protect with honeypot + IP rate limit instead (same idea as comments).
  skip_before_action :verify_authenticity_token, only: :create

  def create
    redirect_path = safe_redirect_path

    if honeypot_filled?
      return redirect_newsletter(redirect_path, "success")
    end

    unless SiteSetting.current.newsletter_configured?
      return redirect_newsletter(redirect_path, "error")
    end

    if Newsletter::RateLimit.limited?(request.remote_ip)
      return redirect_newsletter(redirect_path, "error")
    end

    result = Newsletter::HttpSubscribe.call(email: params[:email], settings: SiteSetting.current)
    Newsletter::RateLimit.record!(request.remote_ip) if result.success? || result.status == :invalid

    status =
      case result.status
      when :success then "success"
      when :invalid then "invalid"
      else "error"
      end

    redirect_newsletter(redirect_path, status)
  end

  private

  def honeypot_filled?
    params[:website].to_s.strip.present?
  end

  def safe_redirect_path
    candidate = params[:redirect_to].presence || request.referer.presence || root_path
    uri = URI.parse(candidate.to_s)

    if uri.is_a?(URI::HTTP)
      return root_path unless uri.host.blank? || uri.host == request.host

      path = uri.path.presence || "/"
      return uri.query.present? ? "#{path}?#{uri.query}" : path
    end

    return root_path unless candidate.to_s.start_with?("/")

    candidate
  rescue URI::InvalidURIError
    root_path
  end

  def redirect_newsletter(redirect_path, status)
    path, query_string = redirect_path.to_s.split("?", 2)
    path = path.presence || "/"
    query = Rack::Utils.parse_nested_query(query_string.to_s)
    query.delete("newsletter")
    query["newsletter"] = status
    target = query.empty? ? path : "#{path}?#{query.to_query}"
    redirect_to "#{target}#newsletter"
  end
end

