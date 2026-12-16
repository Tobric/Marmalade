class ThemeDrop < Liquid::Drop
  def initialize(theme)
    @theme = theme
  end

  def key
    @theme.key
  end

  def name
    @theme.name
  end

  def settings
    @settings ||= ThemeSettingsDrop.new(
      @theme.resolved_settings,
      schema: @theme.settings_schema
    )
  end
end
