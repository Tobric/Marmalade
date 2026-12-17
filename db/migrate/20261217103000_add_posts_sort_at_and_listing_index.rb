class AddPostsSortAtAndListingIndex < ActiveRecord::Migration[8.1]
  def up
    add_column :posts, :sort_at, :datetime

    # Backfill to match former COALESCE(published_at, created_at) ordering.
    execute <<~SQL.squish
      UPDATE posts
      SET sort_at = COALESCE(published_at, created_at)
    SQL

    change_column_null :posts, :sort_at, false

    add_index :posts, [ :status, :sort_at, :id ],
              name: "index_posts_on_status_and_sort_at_and_id",
              order: { sort_at: :desc, id: :desc }

    remove_column :posts, :images_alts, :text if column_exists?(:posts, :images_alts)
  end

  def down
    add_column :posts, :images_alts, :text, default: "{}", null: false unless column_exists?(:posts, :images_alts)
    remove_index :posts, name: "index_posts_on_status_and_sort_at_and_id", if_exists: true
    remove_column :posts, :sort_at, :datetime
  end
end
