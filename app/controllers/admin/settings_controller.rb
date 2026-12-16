module Admin
  class SettingsController < BaseController
    def show
      load_form
    end

    def update
      @settings = SiteSetting.current
      attrs = settings_params
      clear_blank_smtp_password!(attrs)
      clear_blank_newsletter_api_key!(attrs)
      apply_profile_image_removal!(@settings)

      Theme.ensure_bundled!
      theme_for_settings = Theme.find_by(key: theme_settings_theme_key)

      if @settings.update(attrs)
        theme_for_settings&.update_settings!(theme_settings_params) if theme_settings_params.present?
        redirect_to admin_settings_path, notice: "Site settings saved."
      else
        @themes = Theme.order(:name)
        @active_theme = Theme.active
        @theme_schema = @active_theme.settings_schema
        @theme_setting_values = @active_theme.resolved_settings
        flash.now[:alert] = @settings.errors.full_messages.to_sentence
        render :show, status: :unprocessable_entity
      end
    end

    def test_email
      @settings = SiteSetting.current
      unless @settings.smtp_configured?
        redirect_to admin_settings_path, alert: "Configure SMTP host and from address before sending a test email."
        return
      end

      recipient = Current.user.email_address
      CommentsMailer.test_message(to: recipient).deliver_now
      redirect_to admin_settings_path, notice: "Test email sent to #{recipient}."
    rescue StandardError => e
      redirect_to admin_settings_path, alert: "Test email failed: #{e.message}"
    end

    private

    def load_form
      @settings = SiteSetting.current
      Theme.ensure_bundled!
      @themes = Theme.order(:name)
      @active_theme = Theme.active
      @theme_schema = @active_theme.settings_schema
      @theme_setting_values = @active_theme.resolved_settings
    end

    def settings_params
      permitted = params.require(:site_setting).permit(
        :name, :title, :description, :meta_description, :site_url, :profile_image, :profile_image_alt,
        :header_scripts,
        :active_theme_key, :comments_enabled, :comments_approval_required,
        :sitemap_enabled, :menu_json,
        :smtp_host, :smtp_port, :smtp_username, :smtp_password, :smtp_from_address,
        :newsletter_api_url, :newsletter_api_key, :newsletter_list_id,
        :newsletter_http_method, :newsletter_auth_header, :newsletter_auth_value_template,
        :newsletter_json_body, :newsletter_success_message, :newsletter_error_message
      )

      if params[:site_setting][:menu_text].present?
        permitted[:menu_json] = menu_text_to_json(params[:site_setting][:menu_text])
      end

      permitted
    end

    def theme_settings_params
      raw = params[:theme_settings]
      return {} if raw.blank?

      theme = Theme.find_by(key: theme_settings_theme_key)
      keys = theme&.settings_schema&.settings&.map { |setting| setting.id.to_sym } || []
      return {} if keys.empty?

      raw.permit(*keys).to_h
    end

    def theme_settings_theme_key
      params[:theme_settings_theme_key].presence || @settings.active_theme_key
    end

    def apply_profile_image_removal!(settings)
      return unless ActiveModel::Type::Boolean.new.cast(params.dig(:site_setting, :remove_profile_image))

      settings.profile_image.purge_later if settings.profile_image.attached?
    end

    def clear_blank_smtp_password!(attrs)
      return unless attrs.key?(:smtp_password) && attrs[:smtp_password].blank?

      attrs.delete(:smtp_password)
    end

    def clear_blank_newsletter_api_key!(attrs)
      return unless attrs.key?(:newsletter_api_key) && attrs[:newsletter_api_key].blank?

      attrs.delete(:newsletter_api_key)
    end

    def menu_text_to_json(text)
      items = text.to_s.lines.map(&:strip).reject(&:blank?).filter_map { |line|
        title, url = line.split("|", 2).map(&:strip)
        next if title.blank? || url.blank?

        { "title" => title, "url" => url }
      }
      items.to_json
    end
  end
end
