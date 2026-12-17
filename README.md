# Marmalade

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**Marmalade** is a single-blog Rails CMS whose centre of gravity is **beautiful writing**: a calm Lexxy + Action Text editor in admin, Liquid themes out, SQLite on disk — no plugins, no page builder, no multi-tenant sprawl.

Docs: [`docs/project-context.md`](docs/project-context.md) · Theme API: [`docs/theme-api.md`](docs/theme-api.md) · Issues welcome for bugs and questions

---

## Why Marmalade?

Most blogging software grows sideways. WordPress became an operating system for the web. Ghost added memberships, newsletters, and a product company around a CMS. Static generators are elegant until you want comments, search, or a publish button that isn’t a git push.

Marmalade exists for a narrower job: **one person (or small site) writing beautifully, theming with Liquid + CSS, and self-hosting without a plugin marketplace.**

Beautiful writing is not a feature checklist item — it is the product idea. The admin is built so drafting feels quiet enough that you stay in the sentence:

- **Lexxy + Action Text** — rich text with Markdown shortcuts while you type; HTML is the stored form
- **Focus mode** — full-viewport writing surface, ~700px measure, formatting chrome tucked away until you want it (MarkText-inspired burger + word count)
- **Local draft autosave** — browser localStorage so a refresh does not throw away the paragraph you were mid-way through
- **One blog per install** — deliberately not multi-tenant or multi-site
- **Liquid + CSS themes** — layout lives in the theme; themes cannot run Ruby
- **One process, one volume** — Rails 8, SQLite (WAL), Solid Queue/Cache in-process. No Redis, no Node required to run
- **Anti-bloat by design** — features are refused when they pull toward “another WordPress”

If you need plugins, custom post types, memberships, or a page builder, Marmalade is the wrong tool. That is intentional.

### MarkText

[MarkText](https://github.com/marktext/marktext) is the best desktop writing program on the planet. Marmalade’s focus chrome — sparse edges, a small burger, a quiet word count — takes cues from that calm. If the MarkText folks ever want to work with Marmalade on bringing more of that experience into a Rails blogging stack, it would make the world a better place.

## What it is / is not

**It is** a self-hosted blogging platform: posts, tags, comments, search, Atom feed, sitemap/robots, SEO (including JSON-LD), image uploads, and zip-based themes — with admin writing that feels quiet enough to stay in.

**It is not** another page builder. There is no drag-and-drop canvas, no “sections and blocks” product surface, and no admin toggles for header/sidebar/comments — the **theme** decides composition.

**It is not** trying to be another WordPress. No plugin API, no theme marketplace of executable PHP/Ruby, no roles sprawl, no multi-purpose CMS pages for every use case. Extensibility is themes + documented platform behaviour.

Beta scope is **posts-only** on the public site (home, post, tags, search, feed, sitemap). Fixed CMS pages (About/Contact as first-class types) are out of scope for now.

## Marmalade vs the usual options

Honest, short comparison — not a feature war:

| | **Marmalade** | **WordPress** | **Ghost** | **Static (e.g. Hugo)** |
| --- | --- | --- | --- | --- |
| **Job** | Single blog, self-hosted | General-purpose CMS + ecosystem | Blog + memberships / publishing product | Build HTML from files/git |
| **Writing** | Lexxy + Action Text (HTML) | Blocks / classic editor | Editor + product features | Edit files in git |
| **Themes** | Liquid + CSS zip; no Ruby in themes | PHP themes + plugins | Built-in + limited custom | Templates in the generator |
| **Plugins / extensions** | None by design | Huge plugin ecosystem | Apps / integrations, product-shaped | Build pipeline / shortcodes |
| **Data & hosting** | One SQLite volume, one process | MySQL/MariaDB + PHP stack | Usually managed or Node stack | No runtime DB (until you add one) |
| **Best when** | You want less surface area | You need the ecosystem | You want Ghost’s product model | You are fine publishing via git |

## What’s included

- Rich-text posts via **Lexxy / Action Text** (draft / published / scheduled), MarkText-inspired focus mode, local draft autosave, slugs, tags, per-post SEO
- Liquid theme engine with a sandboxed API and a bundled default theme (including Lexxy-edited sidebar/about rich text)
- Comments (Turbo Frames), approval settings
- SQLite FTS5 search
- Atom feed, sitemap, robots, canonical / Open Graph helpers
- **JSON-LD `@graph`** (WebSite, Person/Organization, ProfilePage / BlogPosting), author profile fields, and Twitter/X card meta — microdata removed from the default theme
- Image uploads (JPEG/PNG) with variants, alt text, and inline image captions in the editor
- Site settings with **Simple / Advanced** modes and **per-section save** (validation scoped to the section you save)
- Content export as HTML + uploads (not markdown-as-source)
- Single admin user (Rails 8 built-in authentication)
- Dockerfile / Railway-friendly deploy; Kamal config included
- Hot-path speed work: persisted excerpts, cheap 304s, sanitize-once rendering, deferred image variant jobs

## What isn’t included (on purpose)

- Plugins, page builder, multi-tenancy, custom post types, fixed CMS pages
- Markdown-as-source-of-truth (no `.md` upload / EasyMDE)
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
- Write: `/admin/posts/new` (Focus mode on the post form)
- Settings: `/admin/settings` (Simple | Advanced; save each section)

Override the seed admin with `MARMALADE_ADMIN_EMAIL` and `MARMALADE_ADMIN_PASSWORD`.

Copy [`.env.example`](.env.example) to `.env` for optional local env vars. Never commit `.env` or `config/master.key`.

### Site URL

Set the public **Site URL** in Admin → Site settings (e.g. `https://example.com`), or set env `MARMALADE_SITE_URL` to the same origin. This drives canonical / OG / sitemap / robots / feed absolute URLs so they are not stuck on `127.0.0.1:3000`. Leave blank in local development to keep the request host.

## Writing stack (technical)

- **Editor:** [Lexxy](https://lexxy.dev/) (Lexical-based) wired through Action Text `has_rich_text :body`
- **Storage:** Action Text HTML in `action_text_rich_texts`; `posts.body_html` kept in sync for Liquid themes and FTS
- **Theme rich fields:** `rich_text` settings in `theme.json` (e.g. sidebar) edited with the same Lexxy control; Liquid receives sanitized HTML
- **Focus mode:** `admin--focus` hides nav/meta; Lexxy fills the viewport with a centered ~700px column; top-left burger + word count; click the burger to pin the formatting toolbar sticky (no hover peek); Exit focus / Save stay as quiet overlays
- **Drafts:** Stimulus `draft-autosave` writes the form to `localStorage` and restores after refresh when the local snapshot is newer than the server

## SEO (technical)

- **JSON-LD:** `Seo::JsonLd` builds an `@graph` injected as `page.json_ld` for Liquid layouts
- **Entity type:** Person (default, homepage `ProfilePage`) or Organization (homepage `WebSite` + `mainEntity`)
- **Author profile:** name, URL, and `sameAs` links (one URL per line) in Site settings → SEO; falls back to site name / site root
- **Twitter/X cards:** `twitter:card`, title, description, and image alongside Open Graph in the default layout
- Search pages emit `noindex,follow`

## One day, in an ideal world

A **writer deck OS** for focus-mode writing — online or offline — built around the same calm surface. That is a dream, not a roadmap commitment. For now Marmalade is a single-blog Rails CMS that tries to get out of the way while you write.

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
Only if your WordPress site is essentially a blog. Marmalade is single-blog, Lexxy writing + Liquid themes, no plugins or page builder. It will not grow into a general-purpose CMS.

**Why not just use Ghost?**  
Ghost is excellent if you want that product. Marmalade is smaller: Rails + SQLite, theme-owned HTML, no memberships/newsletters product surface in scope. Pick the shape you want — don’t expect Marmalade to chase Ghost’s roadmap.

**Why Rails and SQLite instead of Node / Postgres?**  
One familiar stack, one process, one data volume. Solid Queue and Solid Cache run in-process for simple self-hosting. No Redis tax for a personal blog.

**Can I run multiple blogs on one install?**  
No. One blog per install by design (Beta and likely beyond). Run another instance if you need another blog.

**How do themes work?**  
Upload a zip of Liquid + CSS. The platform sandboxes rendering and exposes documented drops. Themes cannot run arbitrary code.

**Markdown or Lexxy?**  
Lexxy + Action Text is the writing stack. Markdown shortcuts work in the editor; stored content is HTML. There is no “Load from .md” path. Export is HTML + uploads. Focus mode borrows calm cues from MarkText.

**How does SEO work?**  
Per-post SEO fields in admin, plus site-level Site URL, titles, author/entity profile, JSON-LD `@graph`, Open Graph, and Twitter cards. The default theme no longer uses microdata.

**Is there a plugin system?**  
No. Extensibility is themes + platform behaviour. That constraint is the product.

**How do I back up?**  
Copy the SQLite files and uploads on the data volume. Treat `/rails/storage` (or your volume mount) as the unit of backup. Admin → Export downloads posts as HTML plus images.

**What license?**  
MIT — see [`LICENSE`](LICENSE). Use, modify, and fork freely.

## Contributing

Issues, ideas, and small pull requests are all welcome — no formal process yet. Skim [`docs/project-context.md`](docs/project-context.md) so proposals stay in scope; beyond that, keep changes focused and we’ll figure out the rest together.

## License

MIT — see [`LICENSE`](LICENSE).
