module Images
  # Back-compat wrapper. Prefer Images::Variants.
  # JPEG uploads still get JPEG resize/compress; PNG uploads stay PNG.
  module JpegVariants
    WIDTHS = Variants::WIDTHS
    QUALITY = Variants::JPEG_QUALITY
    DEFAULT_SIZES = Variants::DEFAULT_SIZES

    module_function

    def variant_options(width, content_type: "image/jpeg")
      Variants.variant_options(width, content_type: content_type)
    end

    def variant_for(blob_source, width:)
      Variants.variant_for(blob_source, width: width)
    end

    def process!(blob_source)
      Variants.process!(blob_source)
    end

    def variantable?(blob_source)
      Variants.variantable?(blob_source)
    end

    def processor_available?
      Variants.processor_available?
    end
  end
end
