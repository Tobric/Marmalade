module Posts
  # Maintains the SQLite FTS5 virtual table for published post search.
  class SearchIndex
    TABLE = "posts_fts"

    class << self
      def search(query, limit:, offset: 0)
        tokens = fts_match_query(query)
        return Post.none if tokens.blank?

        ids = connection.select_values(
          sanitize(
            "SELECT rowid FROM #{TABLE} WHERE #{TABLE} MATCH ? ORDER BY rank LIMIT ? OFFSET ?",
            tokens,
            limit,
            offset
          )
        )
        return Post.none if ids.empty?

        # Preserve FTS rank order.
        Post.publicly_visible.with_attached_featured_image.includes(:tags)
          .where(id: ids).sort_by { |post| ids.index(post.id) }
      end

      def count(query)
        tokens = fts_match_query(query)
        return 0 if tokens.blank?

        connection.select_value(
          sanitize("SELECT COUNT(*) FROM #{TABLE} WHERE #{TABLE} MATCH ?", tokens)
        ).to_i
      end

      def upsert(post)
        delete(post.id)
        return unless post.publicly_visible?

        connection.execute(
          sanitize(
            "INSERT INTO #{TABLE}(rowid, title, body) VALUES (?, ?, ?)",
            post.id,
            post.title.to_s,
            post.body_plain_text
          )
        )
      end

      def delete(post_id)
        connection.execute(sanitize("DELETE FROM #{TABLE} WHERE rowid = ?", post_id))
      end

      def rebuild!
        connection.execute("DELETE FROM #{TABLE}")
        Post.publicly_visible.find_each { |post| upsert(post) }
      end

      private

      def connection
        ActiveRecord::Base.connection
      end

      def sanitize(sql, *binds)
        ActiveRecord::Base.sanitize_sql_array([ sql, *binds ])
      end

      # Strip FTS5 operators so user input is treated as plain terms.
      def fts_match_query(raw)
        terms = raw.to_s.downcase.scan(/[a-z0-9]+/).reject { |t| t.length < 2 }
        return nil if terms.empty?

        terms.map { |term| "#{term}*" }.join(" ")
      end
    end
  end
end
