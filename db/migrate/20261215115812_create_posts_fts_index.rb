class CreatePostsFtsIndex < ActiveRecord::Migration[8.1]
  def up
    # One-line definition so schema dump's VIRTUAL_TABLE_REGEX can parse it.
    create_virtual_table :posts_fts, :fts5, [
      "title",
      "body",
      "tokenize = 'porter unicode61'"
    ]

    now = connection.quote(Time.current.utc.strftime("%Y-%m-%d %H:%M:%S"))
    execute <<~SQL
      INSERT INTO posts_fts(rowid, title, body)
      SELECT id, title, body_markdown
      FROM posts
      WHERE status IN ('published', 'scheduled')
        AND published_at IS NOT NULL
        AND published_at <= #{now}
    SQL
  end

  def down
    execute "DROP TABLE IF EXISTS posts_fts"
  end
end

