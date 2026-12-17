class PostsController < ApplicationController
  include LiquidRendering

  allow_unauthenticated_access

  def show
    slug = params[:slug].to_s

    if (post = Post.with_attached_featured_image.with_attached_social_image.includes(:tags).find_public_by_slug(slug))
      render_liquid(
        "post",
        post: post,
        page: {
          title: site_settings.document_title_for_post(post),
          meta_description: post.effective_seo_description,
          canonical_url: post.effective_canonical_url(post_url(post.slug)),
          og_title: post.effective_seo_title,
          og_description: post.effective_seo_description,
          og_image: post.effective_og_image_url(view_context),
          og_type: "article",
          og_url: post.effective_canonical_url(post_url(post.slug)),
          is_post: true,
          schema_type: "WebPage",
          body_class: "single single-post"
        }
      )
    elsif (history = SlugHistory.find_by(slug: slug))
      redirect_to post_path(history.post.slug), status: :moved_permanently
    else
      render_liquid_not_found
    end
  end
end
