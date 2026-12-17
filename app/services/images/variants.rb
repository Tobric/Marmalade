module Images
  # Responsive derivatives for post/site images.
  # JPEG: resize + compress (quality ~80, EXIF stripped) as before.
  # PNG: resize while keeping PNG (no forced JPEG conversion). WebP deferred.
  module Variants
    WIDTHS = [ 480, 800, 1200 ].freeze
    JPEG_QUALITY = 80
    DEFAULT_SIZES = "(max-width: 800px) 100vw, 800px"
    ALLOWED_CONTENT_TYPES = %w[image/jpeg image/png].freeze

    module_function

    def variant_options(width, content_type:)
      base = { resize_to_limit: [ width, width * 4 ] }

      case normalize_content_type(content_type)
      when "image/png"
        base.merge(format: :png, saver: { strip: true })
      else
        base.merge(
          format: :jpeg,
          saver: { quality: JPEG_QUALITY, strip: true }
        )
      end
    end

    def variant_for(blob_source, width:)
      return nil unless variantable?(blob_source)

      blob_source.variant(variant_options(width, content_type: content_type_of(blob_source)))
    end

    def process!(blob_source)
      return unless variantable?(blob_source)

      type = content_type_of(blob_source)
      WIDTHS.each do |width|
        variant = blob_source.variant(variant_options(width, content_type: type))
        # `.processed` no-ops when the derivative already exists; still avoid
        # calling transform when every width is already present.
        next if variant_processed?(variant)

        variant.processed
      end
    rescue LoadError, StandardError => e
      Rails.logger.warn("[images] variant processing unavailable: #{e.class}: #{e.message}")
    end

    def variant_processed?(variant)
      variant.send(:processed?)
    rescue StandardError
      false
    end

    def variantable?(blob_source)
      return false if blob_source.nil?
      return false if blob_source.respond_to?(:attached?) && !blob_source.attached?
      return false unless blob_source.respond_to?(:variant)

      ALLOWED_CONTENT_TYPES.include?(normalize_content_type(content_type_of(blob_source)))
    end

    def allowed_content_type?(content_type)
      ALLOWED_CONTENT_TYPES.include?(normalize_content_type(content_type))
    end

    def jpeg?(content_type)
      normalize_content_type(content_type) == "image/jpeg"
    end

    def png?(content_type)
      normalize_content_type(content_type) == "image/png"
    end

    def processor_available?
      return @processor_available if defined?(@processor_available)

      @processor_available =
        begin
          require "vips"
          true
        rescue LoadError
          begin
            require "mini_magick"
            MiniMagick::Tool::Identify.new # raises if binary missing
            true
          rescue LoadError, StandardError
            false
          end
        end
    end

    def content_type_of(blob_source)
      if blob_source.respond_to?(:content_type)
        blob_source.content_type
      elsif blob_source.respond_to?(:blob)
        blob_source.blob&.content_type
      end
    end

    def normalize_content_type(content_type)
      type = content_type.to_s.downcase
      return "image/jpeg" if type == "image/jpg"

      type
    end
  end
end
