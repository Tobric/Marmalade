feed_root = root_url
feed_self = feed_url(format: :atom)
feed_id_host = URI.parse(feed_root).host

atom_feed(
  language: "en-US",
  root_url: feed_root,
  url: feed_self,
  id: "tag:#{feed_id_host},2005:/feed"
) do |feed|
  feed.title @settings.name
  feed.updated(@posts.first&.updated_at || @settings.updated_at)
  feed.subtitle @settings.description if @settings.description.present?

  @posts.each do |post|
    feed.entry(post, id: post_url(post.slug), url: post_url(post.slug), published: post.published_at, updated: post.updated_at) do |entry|
      entry.title post.title
      entry.content post.body_html, type: "html"
      entry.summary post.effective_seo_description, type: "text" if post.effective_seo_description.present?
      entry.author do |author|
        author.name @settings.name
      end
    end
  end
end
