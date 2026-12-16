class TagDrop < Liquid::Drop
  def initialize(tag, view_context:)
    @tag = tag
    @view = view_context
  end

  def name
    @tag.name
  end

  def slug
    @tag.slug
  end

  def url
    @view.tag_path(@tag.slug)
  end

  def description
    @tag.description.to_s
  end
end
