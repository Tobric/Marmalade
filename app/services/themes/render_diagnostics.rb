module Themes
  # Process-local ring of recent Liquid/theme render failures for the
  # theme-free diagnostics endpoint. Not persisted across deploys/restarts.
  class RenderDiagnostics
    MAX_EVENTS = 25
    TOKEN_ENV = "MARMALADE_DIAGNOSTICS_TOKEN"

    Event = Struct.new(:at, :class_name, :message, :template, :path, keyword_init: true)

    @mutex = Mutex.new
    @events = []

    class << self
      def record!(error, template: nil, path: nil)
        event = Event.new(
          at: Time.current.utc,
          class_name: error.class.name,
          message: error.message.to_s.truncate(500),
          template: template.to_s.presence,
          path: path.to_s.presence
        )
        @mutex.synchronize do
          @events.unshift(event)
          @events.pop while @events.size > MAX_EVENTS
        end
        event
      end

      def events
        @mutex.synchronize { @events.dup }
      end

      def clear!
        @mutex.synchronize { @events.clear }
      end

      def enabled?
        ENV[TOKEN_ENV].to_s.strip.present?
      end

      def token_matches?(given)
        expected = ENV[TOKEN_ENV].to_s.strip
        return false if expected.blank?

        ActiveSupport::SecurityUtils.secure_compare(expected, given.to_s)
      end

      def snapshot
        theme = Theme.active
        cache = Themes::Renderer.template_cache
        limits = cache.values.first&.resource_limits
        {
          recorded_at: Time.current.utc.iso8601,
          theme: {
            key: theme.key,
            source: theme.source,
            root_path: theme.root_path,
            readable: theme.readable?,
            broken: theme.broken?,
            validation_error: theme.validation_error
          },
          template_cache_entries: cache.size,
          resource_limits: {
            render_length_limit: Themes::Renderer::RENDER_LENGTH_LIMIT,
            assign_score_limit: Themes::Renderer::ASSIGN_SCORE_LIMIT,
            sample_cumulative_assign: limits&.cumulative_assign_score,
            sample_assign: limits&.assign_score,
            sample_reached: limits&.reached?
          },
          site_settings_columns: {
            email_delivery: SiteSetting.column_names.include?("email_delivery"),
            schema_entity_type: SiteSetting.column_names.include?("schema_entity_type")
          },
          recent_errors: events
        }
      end

      def to_plain_text
        data = snapshot
        lines = []
        lines << "Marmalade diagnostics (theme-independent)"
        lines << "recorded_at=#{data[:recorded_at]}"
        lines << ""
        lines << "theme.key=#{data[:theme][:key]}"
        lines << "theme.source=#{data[:theme][:source]}"
        lines << "theme.root_path=#{data[:theme][:root_path]}"
        lines << "theme.readable=#{data[:theme][:readable]}"
        lines << "theme.broken=#{data[:theme][:broken]}"
        lines << "theme.validation_error=#{data[:theme][:validation_error]}"
        lines << ""
        lines << "template_cache_entries=#{data[:template_cache_entries]}"
        rl = data[:resource_limits]
        lines << "limits.render_length=#{rl[:render_length_limit]} assign=#{rl[:assign_score_limit]}"
        lines << "sample_cached_template assign=#{rl[:sample_assign]} cumulative_assign=#{rl[:sample_cumulative_assign]} reached=#{rl[:sample_reached]}"
        lines << ""
        cols = data[:site_settings_columns]
        lines << "columns.email_delivery=#{cols[:email_delivery]} schema_entity_type=#{cols[:schema_entity_type]}"
        lines << ""
        lines << "recent_theme_errors=#{data[:recent_errors].size} (max #{MAX_EVENTS}, in-memory)"
        data[:recent_errors].each_with_index do |event, i|
          lines << format(
            "%2d. %s %s: %s template=%s path=%s",
            i + 1,
            event.at.iso8601,
            event.class_name,
            event.message,
            event.template || "-",
            event.path || "-"
          )
        end
        lines.join("\n") + "\n"
      end
    end
  end
end
