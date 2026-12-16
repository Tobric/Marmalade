module Admin
  class ThemesController < BaseController
    def index
      Theme.ensure_bundled!
      @themes = Theme.order(:name)
      @settings = SiteSetting.current
    end

    def create
      theme = Themes::PackageInstaller.call(params.require(:theme_zip), name: params[:name])
      redirect_to admin_themes_path, notice: "Theme “#{theme.name}” uploaded."
    rescue Themes::PackageInstaller::Error, ActionController::ParameterMissing => e
      redirect_to admin_themes_path, alert: e.message
    end

    def activate
      theme = Theme.find(params[:id])
      unless theme.readable? && !theme.broken?
        redirect_to admin_themes_path, alert: "Theme cannot be activated."
        return
      end

      SiteSetting.current.update!(active_theme_key: theme.key)
      redirect_to admin_themes_path, notice: "Activated “#{theme.name}”."
    end

    def destroy
      theme = Theme.find(params[:id])
      if theme.bundled?
        redirect_to admin_themes_path, alert: "Cannot delete the bundled default theme."
        return
      end

      settings = SiteSetting.current
      settings.update!(active_theme_key: Theme::BUNDLED_KEY) if settings.active_theme_key == theme.key
      remove_uploaded_theme_files!(theme)
      theme.destroy!
      redirect_to admin_themes_path, notice: "Theme deleted."
    end

    private

    def remove_uploaded_theme_files!(theme)
      root = theme.absolute_root
      return if root.blank? || !root.exist?

      themes_root = Rails.root.join("storage", "themes")
      return unless themes_root.exist?

      real_root = root.realpath
      real_themes = themes_root.realpath
      return unless real_root.to_s.start_with?("#{real_themes}/")

      FileUtils.rm_rf(real_root)
    end
  end
end
