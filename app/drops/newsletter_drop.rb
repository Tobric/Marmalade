class NewsletterDrop < Liquid::Drop
  def initialize(settings, view_context:)
    @settings = settings
    @view = view_context
  end

  def enabled
    @settings.newsletter_configured?
  end

  def action_url
    @view.newsletter_path
  end

  def success_message
    @settings.newsletter_success_message.to_s
  end

  def error_message
    @settings.newsletter_error_message.to_s
  end

  def message
    status = @view.request.params[:newsletter].to_s
    return nil if status.blank?

    @settings.newsletter_public_message(status)
  end
end
