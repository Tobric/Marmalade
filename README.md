# Marmalade

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**Marmalade** is a single-blog Rails CMS: markdown in, Liquid themes out, SQLite on disk — no plugins, no page builder, no multi-tenant sprawl.

Docs: [`docs/project-context.md`](docs/project-context.md) · Theme API: [`docs/theme-api.md`](docs/theme-api.md) · Issues welcome for bugs and questions

---

## Why Marmalade?

Most blogging software grows sideways. WordPress became an operating system for the web. Ghost added memberships, newsletters, and a product company around a CMS. Static generators are elegant until you want comments, search, or a publish button that isn’t a git push.

Marmalade exists for a narrower job: **one person (or small site) writing posts, theming them with Liquid + CSS, and self-hosting without a plugin marketplace.**

- **One blog per install** — deliberately not multi-tenant or multi-site.
- **Markdown authoring** — upload or edit in admin; no block editor, no page builder.
- **Liquid + CSS themes** — layout lives in the theme; themes cannot run Ruby.
- **One process, one volume** — Rails 8, SQLite (WAL), Solid Queue/Cache in-process. No Redis, no Node required to run.
- **Anti-bloat by design** — features are refused when they pull toward “another WordPress.”

If you need plugins, custom post types, memberships, or a page builder, Marmalade is the wrong tool. That is intentional.

## What it is / is not

**It is** a self-hosted blogging platform: posts, tags, comments, search, Atom feed, sitemap/robots, SEO fields, image uploads, and zip-based themes.

**It is not** another page builder. There is no drag-and-drop canvas, no “sections and blocks” product surface, and no admin toggles for header/sidebar/comments — the **theme** decides composition.

**It is not** trying to be another WordPress. No plugin API, no theme marketplace of executable PHP/Ruby, no roles sprawl, no multi-purpose CMS pages for every use case. Extensibility is themes + documented platform behaviour.

Beta scope is **posts-only** on the public site (home, post, tags, search, feed, sitemap). Fixed CMS pages (About/Contact as first-class types) are out of scope for now.

## Marmalade vs the usual options

Honest, short comparison — not a feature war:

| | **Marmalade** | **WordPress** | **Ghost** | **Static (e.g. Hugo)** |
| --- | --- | --- | --- | --- |
| **Job** | Single blog, self-hosted | General-purpose CMS + ecosystem | Blog + memberships / publishing product | Build HTML from files/git |
| **Themes** | Liquid + CSS zip; no Ruby in themes | PHP themes + plugins | Built-in + limited custom | Templates in the generator |
| **Plugins / extensions** | None by design | Huge plugin ecosystem | Apps / integrations, product-shaped | Build pipeline / shortcodes |
| **Data & hosting** | One SQLite volume, one process | MySQL/MariaDB + PHP stack | Usually managed or Node stack | No runtime DB (until you add one) |
| **Best when** | You want less surface area | You need the ecosystem | You want Ghost’s product model | You are fine publishing via git |

## What’s included

- Markdown posts (draft / published / scheduled), slugs, tags, per-post SEO
- Liquid theme engine with a sandboxed API and a bundled default theme
- Comments (Turbo Frames), approval settings
- SQLite FTS5 search
- Atom feed, sitemap, robots, canonical / Open Graph helpers
- Image uploads (JPEG/PNG) with variants and alt text
- Single admin user (Rails 8 built-in authentication)
- Dockerfile / Railway-friendly deploy; Kamal config included

## What isn’t included (on purpose)

- Plugins, page builder, WYSIWYG / block editor
- Multi-tenancy, custom post types, fixed CMS pages
- Extra user roles, Redis, a required Node/JS bundler
- Headless API platform ambitions

See [`docs/project-context.md`](docs/project-context.md) for the feature admission rule and Beta non-goals.

## Quickstart

Requirements: Ruby **4.0.10** (see `.ruby-version`), SQLite 3. No Node / JS bundler required (importmaps + Propshaft).

```bash
bin/setup          # bundle + credentials (if needed) + db:prepare
bin/rails db:seed  # creates admin@example.com / change-me-now
bin/rails server   # http://127.0.0.1:3000
```

- Public site: `/`
- Health check: `/up`
- Sign in: `/session/new`

Override the seed admin with `MARMALADE_ADMIN_EMAIL` and `MARMALADE_ADMIN_PASSWORD`.

Copy [`.env.example`](.env.example) to `.env` for optional local env vars. Never commit `.env` or `config/master.key`.

### Site URL

Set the public **Site URL** in Admin → Site settings (e.g. `https://example.com`), or set env `MARMALADE_SITE_URL` to the same origin. This drives canonical / OG / sitemap / robots / feed absolute URLs so they are not stuck on `127.0.0.1:3000`. Leave blank in local development to keep the request host.

## Themes

Themes are a zip of **Liquid templates + CSS** (plus optional theme assets). The platform exposes a fixed catalogue of drops and partials; the theme owns layout. Themes cannot execute Ruby.

Theme API: [`docs/theme-api.md`](docs/theme-api.md).

## Deploy

**Story:** one app process, one persistent volume for SQLite + uploads.

### Railway

1. Create a Railway project from this repo (Dockerfile included).
2. Set env:
   - `RAILS_MASTER_KEY` — from your local `config/master.key` after `bin/setup` / `credentials:edit` (do not commit the key)
   - `MARMALADE_SITE_URL` — your public origin, e.g. `https://example.com` (or set Site URL in Admin after first boot)
3. Attach a persistent volume at `/rails/storage` (SQLite + Active Storage).
4. Run migrations on release (`bin/rails db:prepare`), then seed once if you need the bootstrap admin.
5. Point the public domain at the service; keep `MARMALADE_SITE_URL` / Site URL matched to that HTTPS origin.

### Kamal / production notes

Kamal is supported via `config/deploy.yml`; copy [`.kamal/secrets.example`](.kamal/secrets.example) to `.kamal/secrets` (gitignored) for registry / master-key wiring.

- SQLite WAL is enabled via `config/database.yml` pragmas.
- Solid Cache + Solid Queue use separate SQLite files in production; Kamal sets `SOLID_QUEUE_IN_PUMA=true` so jobs run inside Puma (one process).
- Provide `RAILS_MASTER_KEY` (or a local gitignored `config/master.key`) in production.

Performance expectations: [`docs/performance-budget.md`](docs/performance-budget.md).

## FAQ

**Is Marmalade a WordPress replacement?**  
Only if your WordPress site is essentially a blog. Marmalade is single-blog, markdown + Liquid themes, no plugins or page builder. It will not grow into a general-purpose CMS.

**Why not just use Ghost?**  
Ghost is excellent if you want that product. Marmalade is smaller: Rails + SQLite, theme-owned HTML, no memberships/newsletters product surface in scope. Pick the shape you want — don’t expect Marmalade to chase Ghost’s roadmap.

**Why Rails and SQLite instead of Node / Postgres?**  
One familiar stack, one process, one data volume. Solid Queue and Solid Cache run in-process for simple self-hosting. No Redis tax for a personal blog.

**Can I run multiple blogs on one install?**  
No. One blog per install by design (Beta and likely beyond). Run another instance if you need another blog.

**How do themes work?**  
Upload a zip of Liquid + CSS. The platform sandboxes rendering and exposes documented drops. Themes cannot run arbitrary code.

**Markdown or a block editor?**  
Markdown (file upload + admin editor). YAML frontmatter in uploads is rejected; SEO and metadata live in admin fields.

**Is there a plugin system?**  
No. Extensibility is themes + platform behaviour. That constraint is the product.

**How do I back up?**  
Copy the SQLite files and uploads on the data volume. Treat `/rails/storage` (or your volume mount) as the unit of backup.

**What license?**  
MIT — see [`LICENSE`](LICENSE). Use, modify, and fork freely.

## Contributing

Issues, ideas, and small pull requests are all welcome — no formal process yet. Skim [`docs/project-context.md`](docs/project-context.md) so proposals stay in scope; beyond that, keep changes focused and we’ll figure out the rest together.

## License

MIT — see [`LICENSE`](LICENSE).
