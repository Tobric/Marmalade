class CommentDrop < Liquid::Drop
  def initialize(comment)
    @comment = comment
  end

  def author_name
    @comment.author_name
  end

  def body
    ERB::Util.html_escape(@comment.body.to_s).gsub("\n", "<br>\n")
  end

  def created_at
    @comment.created_at&.strftime("%-d %B %Y")
  end

  def created_at_iso
    @comment.created_at&.iso8601
  end
end
