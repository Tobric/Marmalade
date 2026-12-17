class AddExcerptColumnsToPosts < ActiveRecord::Migration[8.1]
  def up
    add_column :posts, :excerpt_html, :text, default: "", null: false
    add_column :posts, :excerpt_has_more, :boolean, default: false, null: false
    add_column :posts, :excerpt_word_limit, :integer

    say_with_time "backfill post excerpts from body_html" do
      word_limit = active_excerpt_word_limit
      Post.reset_column_information
      Post.find_each do |post|
        result = Themes::Summary.call(post.body_html, word_limit: word_limit)
        post.update_columns(
          excerpt_html: result.html.to_s,
          excerpt_has_more: result.has_more,
          excerpt_word_limit: word_limit
        )
      end
    end
  end

  def down
    remove_column :posts, :excerpt_word_limit
    remove_column :posts, :excerpt_has_more
    remove_column :posts, :excerpt_html
  end

  private

  def active_excerpt_word_limit
    theme_key = select_value("SELECT active_theme_key FROM site_settings ORDER BY id ASC LIMIT 1").presence || "default"
    settings_json = select_value("SELECT settings_data FROM themes WHERE key = #{quote(theme_key)} LIMIT 1")
    data = JSON.parse(settings_json.presence || "{}")
    Integer(data["excerpt_word_limit"] || 150)
  rescue JSON::ParserError, ArgumentError, TypeError
    150
  end
end
