class RequestDrop < Liquid::Drop
  def initialize(attrs = {})
    @attrs = attrs.stringify_keys
  end

  def title
    @attrs["title"]
  end

  def meta_description
    @attrs["meta_description"]
  end

  def canonical_url
    @attrs["canonical_url"]
  end

  def og_title
    @attrs["og_title"].presence || title
  end

  def og_description
    @attrs["og_description"].presence || meta_description
  end

  def og_image
    @attrs["og_image"].to_s
  end

  def og_type
    @attrs["og_type"].presence || (is_post ? "article" : "website")
  end

  def og_url
    @attrs["og_url"].presence || canonical_url
  end

  def twitter_card
    @attrs["twitter_card"].presence || (og_image.present? ? "summary_large_image" : "summary")
  end

  def twitter_title
    @attrs["twitter_title"].presence || og_title
  end

  def twitter_description
    @attrs["twitter_description"].presence || og_description
  end

  def twitter_image
    @attrs["twitter_image"].presence || og_image
  end

  def robots
    @attrs["robots"].to_s
  end

  def json_ld
    @attrs["json_ld"].to_s
  end

  def is_home
    !!@attrs["is_home"]
  end

  def is_post
    !!@attrs["is_post"]
  end

  def is_tag
    !!@attrs["is_tag"]
  end

  def is_search
    !!@attrs["is_search"]
  end

  def is_404
    !!@attrs["is_404"]
  end

  def schema_type
    @attrs["schema_type"] || "WebPage"
  end

  def search_query
    @attrs["search_query"].to_s
  end

  def body_class
    @attrs["body_class"].to_s
  end
end
