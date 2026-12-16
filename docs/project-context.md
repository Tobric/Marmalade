# Marmalade — project context (Beta)

Single-blog-per-install Rails 8 blogging platform. Serves plain server-rendered HTML for **posts only**, with Liquid + CSS themes that own layout composition. Hotwire is used only for dynamic parts (comments).

Source plan: Project store `plans/marmalade-mvp-beta.plan.md`. Theme inventory: `internal/wordpress-theme-inventory.md`.

## Decisions

- One blog per install (self-hosted). Multi-tenant is out of scope for the Beta.
- Ruby on Rails 8 with SQLite in **WAL** mode.
- Plain server-rendered HTML by default. No page caching or CDN for the Beta; Hotwire (lazy Turbo Frames) only for dynamic parts.
- **Posts only for the MVP.** Routes: home (post list), single post, feed, sitemap, admin. No About / Contact / fixed CMS pages.
- Themes are Liquid templates and CSS only. No plugins, no arbitrary Ruby.
- **The theme owns composition.** No admin toggle for “include header/sidebar/comments.” The platform exposes a fixed catalogue of drops and partials; the theme’s Liquid decides what to include and where.
- Markdown authoring (upload + EasyMDE). Files containing YAML frontmatter are rejected.
- SEO metadata lives in admin UI fields, not frontmatter.
- Images: JPEG and PNG uploads. JPEGs get automatic resize/compression; PNGs stay PNG (resized variants, no forced JPEG conversion). Admin alt text on each image picker, exposed via Liquid ImageDrop `.alt`. WebP deferred.
- Default theme: recreate a fixed-sidebar classic WordPress theme in Liquid and CSS.
- Auth: Rails 8 built-in authentication for a **single admin user** (no extra roles).
- One-process ops: Solid Queue and Solid Cache on SQLite; `SOLID_QUEUE_IN_PUMA=true` in production (Kamal). Importmaps, no JS bundler / no Node required to run.

## Non-goals (Beta)

Plugins, page builder, WYSIWYG editor, multi-tenancy, custom post types, fixed CMS pages, admin component toggles, user roles beyond one admin, page caching, CDN integration, WebP or AVIF output.

## Feature admission rule

Admit a feature into the Beta only if it:

1. Serves the **posts-only** public surface (or essential admin/ops around it), and
2. Keeps the install **one-process / one-volume** friendly (SQLite, no Redis, no required Node, no separate worker), and
3. Leaves **composition to the theme** (platform exposes data and behaviour; themes decide layout), and
4. Does not pull in a non-goal listed above.

If a request fails any of those, defer it past Beta.

## Build status

- **Skeleton**: Rails 8 app, SQLite + WAL, importmaps + Hotwire, Solid Queue/Cache, built-in auth, `/up` health check.
- **Posts slice (landed)**: Post model (draft/published/scheduled), markdown upload (rejects YAML frontmatter), EasyMDE admin editor, publish-time HTML render + sanitise, flat unique slugs + reserved words + slug history redirects, per-post SEO fields, minimal admin CRUD at `/admin`.
- **Theme slice (landed)**: Liquid gem + sandboxed renderer (API v1), drops, zip upload/validation, bundled default theme (WP port), public routes (`/`, `/:slug`, `/tags/:slug`, `/search`, 404), infinite-scroll feed at `/feed/entries`, Site settings + theme admin. See `docs/theme-api.md`.
- **Comments + FTS search (landed)**: Turbo Frame comments, approval settings, SQLite FTS5 `/search`.
- **Essentials + images (landed)**: Atom `/feed`, settings-controlled `/sitemap.xml` + `/robots.txt`, canonical/Open Graph in Liquid layout, Active Storage featured/additional/social-share images plus site profile picture with JPEG/PNG variants (480/800/1200; JPEG q≈80 + EXIF strip; PNG kept as PNG) and Liquid srcset/lazy helpers + editable alt text. WebP deferred.
- **Random post (landed)**: Platform `GET /random` 302s to a random publicly visible post (home when none); `random` reserved slug; default theme header button.
- **Deferred**: Kamal/Litestream ops polish.

