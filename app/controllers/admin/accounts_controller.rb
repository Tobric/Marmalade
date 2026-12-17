module Admin
  class AccountsController < BaseController
    def show
      @user = Current.user
    end

    def update
      @user = Current.user
      section = params[:section].to_s

      case section
      when "email"
        update_email
      when "password"
        update_password
      else
        redirect_to admin_account_path, alert: "Unknown account section."
      end
    end

    private

    def update_email
      if @user.update(email_params)
        redirect_to admin_account_path, notice: "Email updated."
      else
        flash.now[:alert] = @user.errors.full_messages.to_sentence
        render :show, status: :unprocessable_entity
      end
    end

    def update_password
      unless @user.authenticate(params.require(:user)[:current_password].to_s)
        flash.now[:alert] = "Current password is incorrect."
        render :show, status: :unprocessable_entity
        return
      end

      if @user.update(password_params)
        # Drop other sessions after a password change; keep this one signed in.
        @user.sessions.where.not(id: Current.session.id).destroy_all
        redirect_to admin_account_path, notice: "Password updated."
      else
        flash.now[:alert] = @user.errors.full_messages.to_sentence.presence || "Password could not be updated."
        render :show, status: :unprocessable_entity
      end
    end

    def email_params
      params.require(:user).permit(:email_address)
    end

    def password_params
      params.require(:user).permit(:password, :password_confirmation)
    end
  end
end
