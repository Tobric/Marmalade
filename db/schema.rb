# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_17_143000) do
  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "comments", force: :cascade do |t|
    t.integer "post_id", null: false
    t.string "author_name", null: false
    t.string "author_email"
    t.text "body", null: false
    t.string "status", default: "pending", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ip_address", "created_at"], name: "index_comments_on_ip_address_and_created_at"
    t.index ["post_id", "status"], name: "index_comments_on_post_id_and_status"
    t.index ["post_id"], name: "index_comments_on_post_id"
    t.index ["status"], name: "index_comments_on_status"
  end

  create_table "post_tags", force: :cascade do |t|
    t.integer "post_id", null: false
    t.integer "tag_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id", "tag_id"], name: "index_post_tags_on_post_id_and_tag_id", unique: true
    t.index ["post_id"], name: "index_post_tags_on_post_id"
    t.index ["tag_id"], name: "index_post_tags_on_tag_id"
  end

  create_table "posts", force: :cascade do |t|
    t.string "title", null: false
    t.string "slug", null: false
    t.text "body_html", default: "", null: false
    t.string "status", default: "draft", null: false
    t.datetime "published_at"
    t.string "seo_title"
    t.text "seo_description"
    t.string "canonical_url"
    t.boolean "exclude_from_sitemap", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "featured_image_alt", default: "", null: false
    t.string "social_image_alt", default: "", null: false
    t.datetime "sort_at", null: false
    t.text "excerpt_html", default: "", null: false
    t.boolean "excerpt_has_more", default: false, null: false
    t.integer "excerpt_word_limit"
    t.index ["published_at"], name: "index_posts_on_published_at"
    t.index ["slug"], name: "index_posts_on_slug", unique: true
    t.index ["status", "sort_at", "id"], name: "index_posts_on_status_and_sort_at_and_id", order: { sort_at: :desc, id: :desc }
    t.index ["status"], name: "index_posts_on_status"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "site_settings", force: :cascade do |t|
    t.string "name", default: "Marmalade", null: false
    t.text "description", default: "", null: false
    t.text "menu_json", default: "[]", null: false
    t.text "header_scripts", default: "", null: false
    t.string "active_theme_key", default: "default", null: false
    t.boolean "comments_enabled", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "comments_approval_required", default: true, null: false
    t.boolean "sitemap_enabled", default: true, null: false
    t.string "smtp_host"
    t.integer "smtp_port", default: 587, null: false
    t.text "smtp_username"
    t.text "smtp_password"
    t.string "smtp_from_address"
    t.string "newsletter_api_url"
    t.text "newsletter_api_key"
    t.string "newsletter_list_id"
    t.string "newsletter_http_method", default: "PUT", null: false
    t.string "newsletter_auth_header", default: "Authorization", null: false
    t.string "newsletter_auth_value_template", default: "Bearer {{api_key}}", null: false
    t.text "newsletter_json_body", default: "{\"email_address\":\"{{email}}\",\"status\":\"subscribed\"}", null: false
    t.string "newsletter_success_message", default: "Thanks. You are subscribed.", null: false
    t.string "newsletter_error_message", default: "Sorry, the signup could not be completed. Please try again.", null: false
    t.string "profile_image_alt", default: "", null: false
    t.string "title", default: "", null: false
    t.text "meta_description", default: "", null: false
    t.string "site_url", default: "", null: false
    t.string "schema_entity_type", default: "Person", null: false
    t.string "author_name", default: "", null: false
    t.string "author_url", default: "", null: false
    t.text "author_same_as", default: "", null: false
    t.string "email_delivery", default: "smtp", null: false
    t.string "email_api_provider", default: "resend", null: false
    t.text "email_api_key"
  end

  create_table "slug_histories", force: :cascade do |t|
    t.integer "post_id", null: false
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id"], name: "index_slug_histories_on_post_id"
    t.index ["slug"], name: "index_slug_histories_on_slug", unique: true
  end

  create_table "tags", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.text "description", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_tags_on_slug", unique: true
  end

  create_table "themes", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.string "source", default: "uploaded", null: false
    t.string "root_path"
    t.integer "api_version", default: 1, null: false
    t.text "validation_error"
    t.boolean "broken", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "settings_data", default: "{}", null: false
    t.index ["key"], name: "index_themes_on_key", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "comments", "posts"
  add_foreign_key "post_tags", "posts"
  add_foreign_key "post_tags", "tags"
  add_foreign_key "sessions", "users"
  add_foreign_key "slug_histories", "posts"

  # Virtual tables defined in this database.
  # Note that virtual tables may not work with other database engines. Be careful if changing database.
  create_virtual_table "posts_fts", "fts5", ["title", "body", "tokenize = 'porter unicode61'"]
end
