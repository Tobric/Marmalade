module Themes
  # Resolves Liquid templates inside a theme root. Allows both `name.liquid`
  # (platform templates) and `_name.liquid` / `partials/_name.liquid` (partials).
  class FileSystem
    def initialize(root)
      @root = Pathname.new(root).expand_path
      raise ArgumentError, "theme root missing: #{root}" unless @root.directory?
    end

    def read_template_file(template_path)
      path = resolve(template_path)
      raise Liquid::FileSystemError, "Template not found: #{template_path}" unless path

      path.read
    end

    def resolve(template_path)
      return nil unless template_path.to_s.match?(/\A[a-zA-Z0-9][a-zA-Z0-9_\/-]*\z/)

      candidates_for(template_path).find { |candidate| safe_file?(candidate) }
    end

    private

    def candidates_for(template_path)
      name = template_path.to_s
      base = name.delete_prefix("_")

      [
        @root.join("#{name}.liquid"),
        @root.join("_#{base}.liquid"),
        @root.join("templates", "#{name}.liquid"),
        @root.join("templates", "#{base}.liquid"),
        @root.join("partials", "_#{base}.liquid"),
        @root.join("partials", "#{base}.liquid"),
        @root.join("partials", "#{name}.liquid")
      ]
    end

    def safe_file?(path)
      return false unless path.file?

      path.realpath.to_s.start_with?(@root.realpath.to_s)
    rescue Errno::ENOENT
      false
    end
  end
end
