require "zip"

module Themes
  class PackageValidator
    Result = Struct.new(:ok?, :errors, :manifest, keyword_init: true)

    MAX_BYTES = 5.megabytes
    MAX_FILES = 200
    MAX_UNCOMPRESSED = 15.megabytes

    ALLOWED_EXTENSIONS = %w[
      .liquid .css .js .svg .png .jpg .jpeg .gif .webp .woff .woff2 .json .txt .md .map
    ].freeze

    FORBIDDEN_EXTENSIONS = %w[
      .rb .erb .php .py .pl .sh .bash .zsh .exe .bin .so .dylib .dll .jar .class .rake
    ].freeze

    FORBIDDEN_BASENAMES = %w[Gemfile Rakefile Dockerfile Makefile Procfile].freeze

    def self.call(io_or_path)
      new(io_or_path).call
    end

    def initialize(io_or_path)
      @source = io_or_path
    end

    def call
      errors = []
      entries = []
      total_uncompressed = 0

      Zip::File.open(zip_path) do |zip|
        errors << "theme zip has too many files" if zip.size > MAX_FILES

        zip.each do |entry|
          name = entry.name.to_s
          next if name.end_with?("/")
          next if File.basename(name).start_with?(".")

          if name.include?("..") || name.start_with?("/")
            errors << "illegal path in zip: #{name}"
            next
          end

          basename = File.basename(name)
          ext = File.extname(basename).downcase

          if FORBIDDEN_BASENAMES.include?(basename) || FORBIDDEN_EXTENSIONS.include?(ext)
            errors << "forbidden file: #{name}"
            next
          end

          if ext.present? && !ALLOWED_EXTENSIONS.include?(ext)
            errors << "disallowed extension: #{name}"
            next
          end

          if entry.file? && executable_looking?(entry)
            errors << "executable content not allowed: #{name}"
            next
          end

          total_uncompressed += entry.size
          entries << name
        end
      end

      errors << "theme zip exceeds size limit" if File.size(zip_path) > MAX_BYTES
      errors << "uncompressed theme too large" if total_uncompressed > MAX_UNCOMPRESSED

      unless entries.any? { |path| path_ends_with?(path, "layout.liquid") }
        errors << "missing layout.liquid"
      end
      unless entries.any? { |path| path_ends_with?(path, "home.liquid") }
        errors << "missing home.liquid"
      end

      manifest = parse_manifest(entries)
      if manifest && manifest["api_version"].to_i > Themes::Api::VERSION
        errors << "theme api_version not supported"
      end
      errors.concat(settings_schema_errors(manifest)) if manifest

      Result.new(ok?: errors.empty?, errors: errors.uniq, manifest: manifest)
    rescue Zip::Error => e
      Result.new(ok?: false, errors: [ "invalid zip: #{e.message}" ], manifest: nil)
    ensure
      cleanup_temp!
    end

    private

    def zip_path
      return @source if @source.is_a?(String) || @source.is_a?(Pathname)

      @temp = Tempfile.new([ "theme", ".zip" ])
      @temp.binmode
      IO.copy_stream(@source, @temp)
      @temp.flush
      @temp.path
    end

    def cleanup_temp!
      return unless @temp

      @temp.close!
      @temp = nil
    end

    def path_ends_with?(path, filename)
      File.basename(path) == filename
    end

    def executable_looking?(entry)
      return true if entry.unix_perm && (entry.unix_perm & 0o111).positive?

      head = entry.get_input_stream.read(2)
      entry.get_input_stream.rewind if entry.get_input_stream.respond_to?(:rewind)
      head == "#!"
    rescue StandardError
      false
    end

    def parse_manifest(entries)
      return nil unless entries.any? { |path| path_ends_with?(path, "theme.json") }

      Zip::File.open(zip_path) do |zip|
        entry = zip.entries.find { |e| path_ends_with?(e.name, "theme.json") }
        return nil unless entry

        JSON.parse(entry.get_input_stream.read)
      end
    rescue JSON::ParserError, Zip::Error
      nil
    end

    def settings_schema_errors(manifest)
      schema = Themes::SettingsSchema.new(nil)
      raw = manifest["settings"]
      return [] if raw.nil?
      unless raw.is_a?(Array)
        return [ "theme.json settings must be an array" ]
      end

      raw.each_with_index { |entry, index| schema.send(:add_setting, entry, index) }
      schema.errors
    end
  end
end
