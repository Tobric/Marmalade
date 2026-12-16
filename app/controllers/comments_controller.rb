class CommentsController < ApplicationController
  allow_unauthenticated_access

  before_action :set_post
  before_action :require_comments_enabled

  def index
    load_comments
    render layout: false
  end

  def create
    if Comment.spammy_honeypot?(comment_params[:website])
      # Pretend success so bots do not learn the trap.
      load_comments
      @notice = "Thanks for your comment."
      return render :index, layout: false, status: :ok
    end

    if Comment.rate_limited?(request.remote_ip)
      load_comments
      @alert = "Too many comments from your network. Please try again later."
      return render :index, layout: false, status: :too_many_requests
    end

    @comment = @post.comments.new(comment_params.except(:website))
    @comment.ip_address = request.remote_ip
    @comment.user_agent = request.user_agent.to_s.truncate(500)
    @comment.assign_initial_status!(approval_required: SiteSetting.current.comments_approval_required?)

    if @comment.save
      notify_admin_of_new_comment(@comment)
      load_comments
      @notice = if @comment.approved?
        "Thanks — your comment is live."
      else
        "Thanks — your comment is awaiting moderation."
      end
      @comment = @post.comments.new
      render :index, layout: false, status: :ok
    else
      load_comments
      @alert = @comment.errors.full_messages.to_sentence
      render :index, layout: false, status: :unprocessable_entity
    end
  end

  private

  def set_post
    @post = Post.find_public_by_slug(params[:slug].to_s)
    head :not_found unless @post
  end

  def require_comments_enabled
    return if SiteSetting.current.comments_enabled?

    head :not_found
  end

  def load_comments
    @comments = @post.comments.approved.oldest_first
    @comment ||= @post.comments.new
  end

  def comment_params
    params.require(:comment).permit(:author_name, :author_email, :body, :website)
  end

  def notify_admin_of_new_comment(comment)
    return unless SmtpConfig.configured?

    CommentsMailer.new_comment(comment).deliver_later
  end
end

