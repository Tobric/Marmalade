class ThemeSettingsDrop < Liquid::Drop
  def initialize(values, schema: nil)
    @values = values.transform_keys(&:to_s)
    @schema = schema
    @presented = {}
  end

  def liquid_method_missing(method)
    key = method.to_s
    return nil unless @values.key?(key)

    present(@schema&.find(key), @values[key])
  end

  def to_h
    @values.each_with_object({}) do |(key, value), out|
      out[key] = present(@schema&.find(key), value)
    end
  end

  # Nested convenience matching the former site.about_cue shape when those ids exist.
  def about_cue
    {
      "enabled" => !!@values["about_cue_enabled"],
      "text" => @values["about_cue_text"].to_s
    }
  end

  # Nested convenience matching the former site.share shape when those ids exist.
  def share
    {
      "facebook" => !!@values["share_facebook"],
      "x" => !!@values["share_x"],
      "linkedin" => !!@values["share_linkedin"]
    }
  end

  private

  def present(setting, raw)
    cache_key = setting&.id || raw.object_id
    return @presented[cache_key] if @presented.key?(cache_key)

    @presented[cache_key] =
      if setting&.type == "rich_text"
        HtmlSanitizer.fragment(raw)
      else
        raw
      end
  end
end
