# Theme API (v1)

Platform-invoked Liquid templates: `layout`, `home`, `post`, `tag`, `search`, `404`.

Theme-owned partials (default set): `header`, `sidebar`, `footer`, `entry`, `entry-summary`, `entry-content`, `entry-meta`, `pagination`, `post-nav`, `comments`, `search-form`, `share-links`.

## Drops

- `site` — name (brand), title (homepage document title, falls back to name), description (tagline), url, copyright_year, profile_image (ImageDrop), profile_image_url (string convenience), profile_image_alt, menu, header_scripts, comments_enabled, sitemap_enabled, feed_url, sitemap_url, assets (includes `turbo` when comments need Hotwire)
- `theme` — `key`, `name`, `settings` (values from the active theme’s `theme.json` schema; see Theme settings)
- `post` / `posts` — title, url, absolute_url, `edit_url` (admin edit path when a signed-in session is present; otherwise blank — themes decide placement; default theme shows under the date on singular posts), content, summary.html / summary.has_more (persisted from `body_html` using `theme.settings.excerpt_word_limit`; prefer `{% assign summary = post.summary %}` once per card), dates, featured_image (ImageDrop), social_image (ImageDrop), seo (includes `og_image` URL: social share image, else featured), previous/next, tags, comments_count (avoid in list loops — issues a COUNT per post), comments_enabled
- `pagination` — previous/next, has_more, page, per_page, offset
- `tag` / `tags` — name, slug, url, description
- `comments` — `enabled`, `frame_url` (lazy Turbo Frame src), `count`, enumerable approved comments (`author_name`, `body`, dates)
- `page` — title, meta_description, canonical_url, og_title / og_description / og_image / og_type / og_url, is_home / is_post / is_tag / is_search / is_404, schema_type, search_query, body_class
- `feed` (home only) — url, offset, per_page, has_more for infinite scroll
- `api_version` — integer `1`

### ImageDrop

`url`, `path`, `alt`, `srcset`, `sizes`, `tag` (ready `<img>` with srcset + `loading="lazy"`).

Alt text is set in admin next to each image picker (featured, social share, additional images, site profile). Defaults: featured/social → post title when blank; profile → `"<site name> profile"` when blank; additional images → blank string.

Formats: JPEG and PNG only. JPEG uploads keep the JPEG resize/compress pipeline (480 / 800 / 1200px, quality ~80, EXIF stripped). PNG uploads are accepted and served as PNG (variants resize but do not convert to JPEG). WebP deferred.

Platform SEO routes (not theme templates): `/feed.atom`, `/sitemap.xml` (settings-controlled), `/robots.txt`.

Search is platform-owned (`/search`) over published posts via SQLite FTS5; the theme owns the search form UI and results template.

`/random` is platform-owned: 302 to a random publicly visible post, or home when none. Themes may hardcode `/random` (default theme header button) or use a path helper if exposed.

`{% render %}` is isolated: pass `site`, `page`, `post`, etc. into partials.

## Theme settings

Optional `settings` array in `theme.json`. Each entry:

| Field | Required | Notes |
| --- | --- | --- |
| `id` | yes | Liquid key: `theme.settings.<id>` (lowercase letters, digits, underscore) |
| `type` | yes | `boolean`, `string`, `integer`, `select`, or `rich_text` (`markdown` is accepted as a legacy alias of `rich_text`) |
| `label` | yes | Admin Site settings → Theme Settings field label |
| `default` | no | Used until the admin saves a value (sensible defaults for the default theme match prior Display behaviour) |
| `options` | for `select` | Array of `{ "value", "label" }` |

Values are stored **per theme** (not globally). Admin Site settings renders fields for the *active* theme only; switching themes shows that theme’s schema. Pass `theme` into `{% render %}` partials that need settings.

`rich_text` settings are edited with Lexxy in admin, stored as HTML, and exposed to Liquid as sanitized HTML (same sanitizer allow-list as posts). Sanitize runs once per setting per render — assign into a Liquid variable if you read the same rich_text field in multiple conditions (`{% assign sidebar_html = theme.settings.sidebar %}`).

Examples (default theme):

- `theme.settings.sidebar` — about/sidebar body (omit this setting in themes with no sidebar)
- `theme.settings.excerpt_word_limit`
- `theme.settings.about_cue_enabled` / `theme.settings.about_cue_text`
- Nested convenience when those ids exist: `theme.settings.about_cue.enabled`, `theme.settings.about_cue.text`
- Share toggles: `theme.settings.share_facebook` (etc.) or `theme.settings.share.facebook`

### Theme-author footguns

| Avoid | Why |
| --- | --- |
| Reading `theme.settings.<rich_text>` in many branches without `{% assign %}` | Extra sanitize work (memoized per drop, but assign is clearer) |
| `post.comments_count` inside a list card loop | One `COUNT(*)` per post |
| Relying on runtime `post.summary` before save/backfill | Summaries are persisted on post save; changing `excerpt_word_limit` refreshes them |
| Putting untrusted HTML in `site.header_scripts` | Injected raw into layout (admin trust escape hatch; CSP is off by default) |

Edit in admin: **Site settings → Theme Settings** (below Theme / active theme picker).

## Package

Zip of Liquid + CSS + optional JS/icons + optional `theme.json`. Validated on upload (no Ruby/ERB/executables). Active theme in Site settings; broken themes fall back to bundled `themes/default`.
