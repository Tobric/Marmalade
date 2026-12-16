class PaginationDrop < Liquid::Drop
  def initialize(page:, per_page:, total:, base_path:, offset: nil)
    @page = [ page.to_i, 1 ].max
    @per_page = [ per_page.to_i, 1 ].max
    @total = total.to_i
    @base_path = base_path
    @offset = offset
  end

  def page
    @page
  end

  def per_page
    @per_page
  end

  def total
    @total
  end

  def offset
    @offset || ((@page - 1) * @per_page)
  end

  def total_pages
    return 1 if @total.zero?

    (@total.to_f / @per_page).ceil
  end

  def has_more
    offset + @per_page < @total
  end

  def previous
    return nil if @page <= 1

    {
      "url" => path_for(@page - 1),
      "label" => "newer"
    }
  end

  def next
    return nil unless has_more

    {
      "url" => path_for(@page + 1),
      "label" => "older"
    }
  end

  private

  def path_for(page)
    joiner = @base_path.include?("?") ? "&" : "?"
    "#{@base_path}#{joiner}page=#{page}"
  end
end
