# Theme-free, admin-free diagnostics. Renders plain text so Liquid failures
# cannot blank this page. Disabled unless MARMALADE_DIAGNOSTICS_TOKEN is set.
# Inherits ActionController::Base (not ApplicationController) to skip Liquid,
# session, SiteSetting URL options, and the modern-browser gate (curl-friendly).
class DiagnosticsController < ActionController::Base
  def show
    unless Themes::RenderDiagnostics.enabled? && Themes::RenderDiagnostics.token_matches?(params[:token])
      head :not_found
      return
    end

    render plain: Themes::RenderDiagnostics.to_plain_text, content_type: "text/plain; charset=utf-8"
  end
end
