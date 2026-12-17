class MigratePostsToActionText < ActiveRecord::Migration[8.1]
  def up
    say_with_time "migrating post markdown bodies to Action Text" do
      rows = select_all("SELECT id, body_markdown, body_html FROM posts")
      rows.each do |row|
        html = row["body_html"].to_s
        markdown = row["body_markdown"].to_s
        html = MarkdownRenderer.render(markdown) if html.blank? && markdown.present?
        next if html.blank?

        existing = ActionText::RichText.find_by(record_type: "Post", record_id: row["id"], name: "body")
        if existing
          existing.update!(body: html)
        else
          ActionText::RichText.create!(
            record_type: "Post",
            record_id: row["id"],
            name: "body",
            body: html
          )
        end

        if row["body_html"].to_s.blank?
          execute ActiveRecord::Base.sanitize_sql_array(
            [ "UPDATE posts SET body_html = ? WHERE id = ?", html, row["id"] ]
          )
        end
      end
    end

    remove_column :posts, :body_markdown, :text
  end

  def down
    add_column :posts, :body_markdown, :text, null: false, default: ""

    ActionText::RichText.where(record_type: "Post", name: "body").find_each do |rich|
      plain = rich.body&.to_plain_text.to_s
      execute ActiveRecord::Base.sanitize_sql_array(
        [ "UPDATE posts SET body_markdown = ? WHERE id = ?", plain, rich.record_id ]
      )
    end
  end
end
