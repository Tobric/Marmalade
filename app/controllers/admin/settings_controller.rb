module Admin
  class SettingsController < BaseController
    def show
      load_form
    end

    def update
      @settings = SiteSetting.current
      section = params[:section].to_s.presence
      @settings.validation_section = section

      if section == "theme_settings"
        update_theme_settings_only!
        return
      end

      attrs = settings_params_for(section)
      clear_blank_smtp_password!(attrs) if section.blank? || section == "smtp"
      clear_blank_email_api_key!(attrs) if section.blank? || section == "smtp"
      clear_blank_newsletter_api_key!(attrs) if section.blank? || section == "newsletter"
      apply_profile_image_removal!(@settings) if section.blank? || section == "branding"

      Theme.ensure_bundled!
      theme_for_settings = Theme.find_by(key: theme_settings_theme_key)

      if @settings.update(attrs)
        if (section.blank? || section == "theme_settings") && theme_settings_params.present?
          theme_for_settings&.update_settings!(theme_settings_params)
        end
        redirect_to admin_settings_path(anchor: section.presence), notice: section_saved_notice(section)
      else
        load_form_locals
        flash.now[:alert] = @settings.errors.full_messages.to_sentence
        render :show, status: :unprocessable_entity
      end
    end

    def test_email
      @settings = SiteSetting.current
      unless @settings.email_configured?
        redirect_to admin_settings_path, alert: "Configure email delivery (SMTP or an HTTPS API) before sending a test email."
        return
      end

      recipient = Current.user.email_address
      CommentsMailer.test_message(to: recipient).deliver_now
      redirect_to admin_settings_path, notice: "Test email sent to #{recipient}."
    rescue StandardError => e
      redirect_to admin_settings_path, alert: "Test email failed: #{SmtpConfig.humanize_delivery_error(e, @settings)}"
    end

    private

    def update_theme_settings_only!
      Theme.ensure_bundled!
      theme = Theme.find_by(key: theme_settings_theme_key)
      if theme && theme_settings_params.present?
        theme.update_settings!(theme_settings_params)
        redirect_to admin_settings_path(anchor: "theme-settings"), notice: "Theme settings saved."
      else
        redirect_to admin_settings_path(anchor: "theme-settings"), alert: "Nothing to save for theme settings."
      end
    end

    def load_form
      @settings = SiteSetting.current
      load_form_locals
    end

    def load_form_locals
      Theme.ensure_bundled!
      @themes = Theme.order(:name)
      @active_theme = Theme.active
      @theme_schema = @active_theme.settings_schema
      @theme_setting_values = @active_theme.resolved_settings
    end

    def settings_params_for(section)
      permitted_keys =
        case section
        when nil, ""
          SiteSetting::SECTIONS.values.flatten
        when "branding", "menu", "theme", "comments", "seo", "newsletter", "smtp", "advanced"
          SiteSetting::SECTIONS.fetch(section.to_sym)
        else
          []
        end

      permitted = params.fetch(:site_setting, {}).permit(*permitted_keys, :menu_text, :remove_profile_image)

      if (section.blank? || section == "menu") && params.dig(:site_setting, :menu_text).present?
        permitted[:menu_json] = menu_text_to_json(params[:site_setting][:menu_text])
      end

      # Drop helper-only keys that are not attributes.
      permitted.delete(:menu_text)
      permitted.delete(:remove_profile_image)
      # Blank file inputs must not clear an existing profile picture.
      permitted.delete(:profile_image) if permitted[:profile_image].blank?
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

    def clear_blank_email_api_key!(attrs)
      return unless attrs.key?(:email_api_key) && attrs[:email_api_key].blank?

      attrs.delete(:email_api_key)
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

    def section_saved_notice(section)
      return "Site settings saved." if section.blank?

      "#{section.tr('_', ' ').capitalize} saved."
    end
  end
end
