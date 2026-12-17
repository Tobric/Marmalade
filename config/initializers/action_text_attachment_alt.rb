# Lexxy stores image accessibility text as an `alt` attribute on
# <action-text-attachment>. Rails' Attachment allowlist omitted it, so public
# render/sanitize dropped alt. Keep caption + alt as first-class attributes.
Rails.application.config.to_prepare do
  attrs = ActionText::Attachment::ATTRIBUTES
  attrs << "alt" unless attrs.include?("alt")

  ActionText::Attachment.class_eval do
    def alt
      node_attributes["alt"].presence
    end
  end
end
