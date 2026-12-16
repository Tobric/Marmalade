# Exposes comment state to Liquid. Approved bodies are listed for themes that
# render inline; the default theme lazy-loads Hotwire UI via +frame_url+.
class CommentsDrop < Liquid::Drop
  def initialize(enabled: false, frame_url: nil, comments: [])
    @enabled = enabled
    @frame_url = frame_url
    @comments = Array(comments)
  end

  def enabled
    @enabled
  end

  def frame_url
    @frame_url
  end

  def empty?
    @comments.empty?
  end

  def count
    @comments.size
  end

  def each(&block)
    @comments.map { |comment| CommentDrop.new(comment) }.each(&block)
  end

  def to_liquid
    self
  end
end
