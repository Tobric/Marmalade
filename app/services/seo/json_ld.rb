module Seo
  # Builds a schema.org @graph for the public layout <script type="application/ld+json">.
  class JsonLd
    def initialize(settings:, view:, page: {}, post: nil)
      @settings = settings
      @view = view
      @page = page.stringify_keys
      @post = post
    end

    def document
      { "@context" => "https://schema.org", "@graph" => graph.compact }
    end

    def to_json(*_args)
      ERB::Util.json_escape(JSON.generate(document))
    end

    private

    def graph
      nodes = [ entity_node ]
      # Organization homepage uses WebSite as the page type — emit one WebSite node only.
      if homepage_is_website?
        nodes.unshift(website_node.merge("mainEntity" => { "@id" => entity_id }))
      else
        nodes.unshift(website_node)
        nodes << page_node
      end
      nodes << article_node if @post
      nodes
    end

    def homepage_is_website?
      !!@page["is_home"] && @page["schema_type"].to_s == "WebSite"
    end

    def site_id
      "#{site_root_url}#website"
    end

    def entity_id
      "#{site_root_url}##{entity_fragment}"
    end

    def entity_fragment
      person? ? "person" : "organization"
    end

    def person?
      @settings.schema_entity_person?
    end

    def site_root_url
      @view.root_url
    end

    def website_node
      {
        "@type" => "WebSite",
        "@id" => site_id,
        "url" => site_root_url,
        "name" => @settings.name,
        "description" => @settings.effective_meta_description.presence,
        "publisher" => { "@id" => entity_id },
        "inLanguage" => "en"
      }.compact
    end

    def entity_node
      node = {
        "@type" => @settings.schema_entity_type,
        "@id" => entity_id,
        "name" => @settings.effective_author_name,
        "url" => @settings.effective_author_url(@view)
      }

      same_as = @settings.author_same_as_urls
      node["sameAs"] = same_as if same_as.any?

      image = @settings.profile_image_url(@view)
      if image.present?
        node[person? ? "image" : "logo"] = image
      end

      node.compact
    end

    def page_node
      url = @page["canonical_url"].presence || @page["og_url"].presence || @view.request.original_url
      page_id = "#{url.to_s.sub(/#\z/, '')}#webpage"
      # Article lives in article_node; the wrapping document stays a WebPage.
      schema_type = if @post
        "WebPage"
      else
        @page["schema_type"].presence || "WebPage"
      end

      node = {
        "@type" => schema_type,
        "@id" => page_id,
        "url" => url,
        "name" => @page["title"].presence || @settings.name,
        "description" => @page["meta_description"].presence,
        "isPartOf" => { "@id" => site_id },
        "inLanguage" => "en"
      }

      if @page["is_home"]
        node["mainEntity"] = { "@id" => entity_id }
      end

      if @page["og_image"].present?
        node["primaryImageOfPage"] = { "@type" => "ImageObject", "url" => @page["og_image"] }
      end

      node.compact
    end

    def article_node
      url = @post.effective_canonical_url(@view.post_url(@post.slug))
      {
        "@type" => "Article",
        "@id" => "#{url}#article",
        "headline" => @post.effective_seo_title,
        "description" => @post.effective_seo_description.presence,
        "datePublished" => (@post.published_at || @post.created_at)&.iso8601,
        "dateModified" => @post.updated_at&.iso8601,
        "mainEntityOfPage" => { "@id" => "#{url}#webpage" },
        "author" => { "@id" => entity_id },
        "publisher" => { "@id" => entity_id },
        "image" => @post.effective_og_image_url(@view).presence,
        "inLanguage" => "en"
      }.compact
    end
  end
end
