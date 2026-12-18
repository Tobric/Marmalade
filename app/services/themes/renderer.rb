module Themes
  class Renderer
    class RenderError < StandardError; end

    RENDER_LENGTH_LIMIT = 1_000_000
    # Must cover `content_for_layout` (full page body string scored at Context init)
    # plus captured `{% render %}` partial output in the same render.
    ASSIGN_SCORE_LIMIT = RENDER_LENGTH_LIMIT
    # Soft ceiling so theme edits / uploads cannot grow the process-wide cache without bound.
    MAX_TEMPLATE_CACHE_ENTRIES = 64

    @template_cache = {}
    @template_cache_mutex = Mutex.new

    class << self
      attr_reader :template_cache, :template_cache_mutex

      def render(template_name, assigns: {}, registers: {}, theme: nil)
        new(theme: theme).render(template_name, assigns: assigns, registers: registers)
      end

      def render_partial(partial_name, assigns: {}, registers: {}, theme: nil)
        new(theme: theme).render_partial(partial_name, assigns: assigns, registers: registers)
      end

      def clear_template_cache!
        template_cache_mutex.synchronize { template_cache.clear }
      end
    end

    def initialize(theme: nil)
      @theme = theme || Theme.active
      @root = @theme.absolute_root
      raise RenderError, "theme root missing" unless @root&.directory?
      @file_systems = {}
    end

    def render(template_name, assigns: {}, registers: {})
      with_fallback(template_name) do |theme|
        body = render_template(theme, template_name, assigns, registers)
        layout_assigns = assigns.merge("content_for_layout" => body)
        render_template(theme, "layout", layout_assigns, registers)
      end
    end

    def render_partial(partial_name, assigns: {}, registers: {})
      with_fallback(partial_name) do |theme|
        render_template(theme, partial_name, assigns, registers)
      end
    end

    private

    def with_fallback(label)
      yield @theme
    rescue RenderError, Liquid::Error => e
      raise if @theme.bundled?

      @theme.mark_broken!("#{label}: #{e.message}")
      if SiteSetting.current.active_theme_key == @theme.key
        SiteSetting.current.update!(active_theme_key: Theme::BUNDLED_KEY)
      end
      @theme = Theme.ensure_bundled!
      @root = @theme.absolute_root
      @file_systems = {}
      yield @theme
    end

    def render_template(theme, name, assigns, registers)
      fs = file_system_for(theme)
      template = compiled_template(theme, name, fs)
      template.render!(
        stringify_keys(assigns),
        registers: registers.merge(file_system: fs),
        strict_variables: false,
        strict_filters: true
      )
    rescue Liquid::FileSystemError => e
      raise RenderError, e.message
    end

    def file_system_for(theme)
      key = theme.id || theme.key
      @file_systems[key] ||= FileSystem.new(theme.absolute_root)
    end

    def compiled_template(theme, name, fs)
      path = fs.resolve(name)
      raise RenderError, "Template not found: #{name}" unless path

      mtime = path.mtime.to_i
      cache_key = "#{theme.key}:#{name}:#{mtime}:#{path}"
      family_prefix = "#{theme.key}:#{name}:"

      self.class.template_cache_mutex.synchronize do
        cache = self.class.template_cache
        if (hit = cache[cache_key])
          next hit
        end

        # Drop older mtimes for the same theme+template so edits do not stack forever.
        cache.delete_if { |key, _| key.start_with?(family_prefix) && key != cache_key }

        source = path.read
        env = liquid_environment(fs)
        parsed = Liquid::Template.parse(source, environment: env)
        cache[cache_key] = parsed

        while cache.size > MAX_TEMPLATE_CACHE_ENTRIES
          cache.shift
        end

        parsed
      end
    end

    def liquid_environment(file_system)
      Liquid::Environment.build(error_mode: :strict, file_system: file_system) do |environment|
        # Per-render limits only. Liquid::Template keeps one ResourceLimits for its
        # lifetime; cumulative_* scores never reset across renders. Caching compiled
        # templates (see compiled_template) would eventually trip MemoryError on every
        # public page once cumulative_assign_score_limit is exhausted.
        environment.default_resource_limits = {
          render_length_limit: RENDER_LENGTH_LIMIT,
          assign_score_limit: ASSIGN_SCORE_LIMIT
        }
      end
    end

    def stringify_keys(hash)
      hash.each_with_object({}) do |(key, value), out|
        out[key.to_s] = value
      end
    end
  end
end
