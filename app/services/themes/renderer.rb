module Themes
  class Renderer
    class RenderError < StandardError; end

    RENDER_LENGTH_LIMIT = 1_000_000
    ASSIGN_SCORE_LIMIT = 50_000

    def self.render(template_name, assigns: {}, registers: {})
      new.render(template_name, assigns: assigns, registers: registers)
    end

    def self.render_partial(partial_name, assigns: {}, registers: {})
      new.render_partial(partial_name, assigns: assigns, registers: registers)
    end

    def initialize(theme: nil)
      @theme = theme || Theme.active
      @root = @theme.absolute_root
      raise RenderError, "theme root missing" unless @root&.directory?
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
      yield @theme
    end

    def render_template(theme, name, assigns, registers)
      fs = FileSystem.new(theme.absolute_root)
      source = fs.read_template_file(name)
      env = liquid_environment(fs)
      template = Liquid::Template.parse(source, environment: env)
      template.render!(
        stringify_keys(assigns),
        registers: registers.merge(file_system: fs),
        strict_variables: false,
        strict_filters: true
      )
    rescue Liquid::FileSystemError => e
      raise RenderError, e.message
    end

    def liquid_environment(file_system)
      Liquid::Environment.build(error_mode: :strict, file_system: file_system) do |environment|
        environment.default_resource_limits = {
          render_length_limit: RENDER_LENGTH_LIMIT,
          assign_score_limit: ASSIGN_SCORE_LIMIT,
          cumulative_assign_score_limit: ASSIGN_SCORE_LIMIT * 10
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
