xml.instruct! :xml, version: "1.0", encoding: "UTF-8"
xml.urlset xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9" do
  xml.url do
    xml.loc root_url
    xml.changefreq "daily"
    xml.priority "1.0"
    xml.lastmod (@posts.first&.updated_at || @settings.updated_at).utc.iso8601
  end

  @posts.each do |post|
    xml.url do
      xml.loc post_url(post.slug)
      xml.lastmod post.updated_at.utc.iso8601
      xml.changefreq "weekly"
      xml.priority "0.8"
    end
  end
end
