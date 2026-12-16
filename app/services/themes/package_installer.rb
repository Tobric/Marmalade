require "zip"

module Themes
  class PackageInstaller
    class Error < StandardError; end

    def self.call(uploaded_file, name: nil)
      new(uploaded_file, name: name).call
    end

    def initialize(uploaded_file, name: nil)
      @uploaded_file = uploaded_file
      @name = name
    end

    def call
      validation = PackageValidator.call(@uploaded_file.tempfile || @uploaded_file)
      raise Error, validation.errors.join(", ") unless validation.ok?

      key = unique_key(suggested_key(validation.manifest))
      dest = Rails.root.join("storage", "themes", key)
      FileUtils.rm_rf(dest)
      FileUtils.mkdir_p(dest)

      extract_zip(dest)

      unless Theme.new(key: key, name: display_name(validation.manifest), source: :uploaded, root_path: dest.to_s).readable?
        FileUtils.rm_rf(dest)
        raise Error, "extracted theme is missing required templates"
      end

      Theme.create!(
        key: key,
        name: display_name(validation.manifest),
        source: :uploaded,
        root_path: dest.to_s,
        api_version: (validation.manifest && validation.manifest["api_version"]).to_i.presence || Themes::Api::VERSION,
        broken: false
      )
    end

    private

    def extract_zip(dest)
      path = @uploaded_file.tempfile&.path || @uploaded_file.path
      Zip::File.open(path) do |zip|
        zip.each do |entry|
          next if entry.name.end_with?("/")
          next if File.basename(entry.name).start_with?(".")
          next if entry.name.include?("..")

          target = dest.join(entry.name)
          FileUtils.mkdir_p(target.dirname)
          entry.extract(target) { true }
        end
      end
    end

    def suggested_key(manifest)
      raw = (manifest && manifest["key"]) || (manifest && manifest["name"]) || @name || "theme"
      Post.normalize_slug(raw).presence || "theme"
    end

    def unique_key(base)
      candidate = base
      n = 2
      while Theme.exists?(key: candidate)
        candidate = "#{base}-#{n}"
        n += 1
      end
      candidate
    end

    def display_name(manifest)
      (manifest && manifest["name"]).presence || @name.presence || "Uploaded theme"
    end
  end
end
