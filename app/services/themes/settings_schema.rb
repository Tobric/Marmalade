module Themes
  # Parses and validates the optional `settings` array in theme.json.
  #
  # Each setting:
  #   id (required) — Liquid key under theme.settings.<id>
  #   type — boolean | string | integer | select | rich_text | markdown (legacy alias of rich_text)
  #   label — admin field label
  #   default — used when no stored value
  #   options — for select: [{ "value" => "...", "label" => "..." }, ...]
  # rich_text is stored as HTML; Liquid exposes sanitized HTML.
  class SettingsSchema
    TYPES = %w[boolean string integer select rich_text markdown].freeze
    ID_FORMAT = /\A[a-z][a-z0-9_]*\z/

    Setting = Struct.new(:id, :type, :label, :default, :options, keyword_init: true)

    attr_reader :settings, :errors

    def self.load(theme_or_root)
      new(theme_or_root).tap(&:parse!)
    end

    def initialize(theme_or_root)
      @source = theme_or_root
      @settings = []
      @errors = []
      @by_id = {}
    end

    def parse!
      data = read_manifest
      return self if data.nil?

      raw = data["settings"]
      return self if raw.nil?
      unless raw.is_a?(Array)
        @errors << "theme.json settings must be an array"
        return self
      end

      raw.each_with_index { |entry, index| add_setting(entry, index) }
      self
    end

    def valid?
      @errors.empty?
    end

    def find(id)
      @by_id[id.to_s]
    end

    def defaults
      @settings.each_with_object({}) do |setting, out|
        out[setting.id] = setting.default
      end
    end

    # Merge stored values with schema defaults; coerce and drop unknown keys.
    def resolve(stored)
      stored = stringify_keys(stored)
      @settings.each_with_object({}) do |setting, out|
        raw = stored.key?(setting.id) ? stored[setting.id] : setting.default
        out[setting.id] = coerce(setting, raw)
      end
    end

    # Coerce a params-style hash of submitted values for known settings only.
    def coerce_input(input)
      input = stringify_keys(input)
      @settings.each_with_object({}) do |setting, out|
        next unless input.key?(setting.id)

        out[setting.id] = coerce(setting, input[setting.id])
      end
    end

    private

    def read_manifest
      root = theme_root
      return nil unless root

      path = root.join("theme.json")
      return {} unless path.file?

      JSON.parse(path.read)
    rescue JSON::ParserError
      @errors << "theme.json is not valid JSON"
      nil
    end

    def theme_root
      case @source
      when Theme
        @source.absolute_root
      when Pathname
        @source
      when String
        Pathname.new(@source)
      else
        nil
      end
    end

    def add_setting(entry, index)
      unless entry.is_a?(Hash)
        @errors << "settings[#{index}] must be an object"
        return
      end

      id = entry["id"].to_s
      type = normalize_type(entry["type"].to_s)
      label = entry["label"].to_s

      if id.blank? || id !~ ID_FORMAT
        @errors << "settings[#{index}] has invalid id"
        return
      end
      if @by_id.key?(id)
        @errors << "duplicate setting id: #{id}"
        return
      end
      unless TYPES.include?(type)
        @errors << "settings[#{index}] (#{id}) has invalid type"
        return
      end
      if label.blank?
        @errors << "settings[#{index}] (#{id}) needs a label"
        return
      end

      options = normalize_options(entry["options"], id, type)
      return if type == "select" && options.nil?

      default, default_error = coerce_default(type, entry.key?("default") ? entry["default"] : fallback_default(type), options)
      if default_error
        @errors << "setting #{id}: #{default_error}"
        return
      end

      setting = Setting.new(id: id, type: type, label: label, default: default, options: options)
      @settings << setting
      @by_id[id] = setting
    end

    def normalize_type(type)
      type == "markdown" ? "rich_text" : type
    end

    def normalize_options(raw, id, type)
      return nil unless type == "select"

      unless raw.is_a?(Array) && raw.any?
        @errors << "setting #{id}: select needs options"
        return nil
      end

      options = raw.filter_map { |opt|
        next unless opt.is_a?(Hash)

        value = (opt["value"] || opt[:value]).to_s
        opt_label = (opt["label"] || opt[:label] || value).to_s
        next if value.blank?

        { "value" => value, "label" => opt_label }
      }

      if options.empty?
        @errors << "setting #{id}: select needs options"
        return nil
      end

      options
    end

    def fallback_default(type)
      case type
      when "boolean" then false
      when "integer" then 0
      when "string", "select", "rich_text", "markdown" then ""
      end
    end

    def coerce_default(type, raw, options)
      value = coerce_value(type, raw, options)
      if type == "select" && options && options.none? { |opt| opt["value"] == value }
        return [ nil, "default is not a valid option" ]
      end
      [ value, nil ]
    rescue ArgumentError => e
      [ nil, e.message ]
    end

    def coerce(setting, raw)
      coerce_value(setting.type, raw, setting.options)
    rescue ArgumentError
      setting.default
    end

    def coerce_value(type, raw, options)
      case type
      when "boolean"
        ActiveModel::Type::Boolean.new.cast(raw) || false
      when "integer"
        Integer(raw)
      when "string", "rich_text", "markdown"
        raw.nil? ? "" : raw.to_s
      when "select"
        value = raw.nil? ? "" : raw.to_s
        if options && options.none? { |opt| opt["value"] == value }
          raise ArgumentError, "value is not a valid option"
        end
        value
      else
        raise ArgumentError, "unknown type"
      end
    end

    def stringify_keys(hash)
      return {} if hash.blank?

      hash.each_with_object({}) { |(key, value), out| out[key.to_s] = value }
    end
  end
end
