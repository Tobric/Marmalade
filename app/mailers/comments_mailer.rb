class CommentsMailer < ApplicationMailer
  def new_comment(comment)
    @comment = comment
    @post = comment.post
    @settings = SiteSetting.current

    mail(
      to: admin_recipients,
      subject: "[#{@settings.name}] New comment on “#{@post.title}”"
    )
  end

  def test_message(to:)
    @settings = SiteSetting.current
    mail(to: to, subject: "[#{@settings.name}] Email test")
  end

  private

  def admin_recipients
    User.order(:id).limit(1).pluck(:email_address)
  end
end
