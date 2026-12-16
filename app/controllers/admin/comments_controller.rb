module Admin
  class CommentsController < BaseController
    before_action :set_comment, only: %i[approve reject]

    def index
      @filter = params[:filter].presence_in(%w[pending approved rejected all]) || "pending"
      scope = Comment.includes(:post).newest_first
      @comments = case @filter
      when "all" then scope
      else scope.where(status: @filter)
      end
      @pending_count = Comment.pending.count
    end

    def approve
      @comment.approved!
      redirect_to admin_comments_path(filter: params[:filter]), notice: "Comment approved."
    end

    def reject
      @comment.rejected!
      redirect_to admin_comments_path(filter: params[:filter]), notice: "Comment rejected."
    end

    private

    def set_comment
      @comment = Comment.find(params[:id])
    end
  end
end
