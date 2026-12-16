class ImageDrop < Liquid::Drop
  def initialize(attachment, view_context:, alt: nil)
    @attachment = attachment
    @view = view_context
    @alt = alt
  end

  def present?
    @attachment&.attached?
  end

  def blank?
    !present?
  end

  def url
    return "" unless present?

    @view.rails_blob_url(@attachment, only_path: false)
  end

  def path
    return "" unless present?

    @view.rails_blob_path(@attachment, only_path: true)
  end

  def alt
    @alt.to_s
  end

  def width
    @attachment.metadata["width"] if present?
  end

  def height
    @attachment.metadata["height"] if present?
  end

  def srcset
    return "" unless present?

    Images::Variants::WIDTHS.filter_map { |w|
      variant = Images::Variants.variant_for(@attachment, width: w)
      next unless variant

      "#{@view.rails_representation_url(variant, only_path: false)} #{w}w"
    }.join(", ")
  rescue StandardError => e
    Rails.logger.warn("[images] srcset failed: #{e.class}: #{e.message}")
    ""
  end

  def sizes
    Images::Variants::DEFAULT_SIZES
  end

  # Safe HTML for themes that want a ready-made responsive <img>.
  def tag
    return "" unless present?

    attrs = {
      "src" => url,
      "alt" => alt,
      "loading" => "lazy",
      "decoding" => "async"
    }
    set = srcset
    if set.present?
      attrs["srcset"] = set
      attrs["sizes"] = sizes
    end

    attr_html = attrs.map { |k, v| "#{k}=\"#{ERB::Util.html_escape(v)}\"" }.join(" ")
    "<img #{attr_html}>"
  end

  def to_s
    tag
  end
end
