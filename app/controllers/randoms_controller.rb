class RandomsController < ApplicationController
  allow_unauthenticated_access

  def show
    post = Post.publicly_visible.order(Arel.sql("RANDOM()")).first

    if post
      redirect_to post_path(post.slug), status: :found
    else
      redirect_to root_path, status: :found
    end
  end
end
