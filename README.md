# Marmalade

Single-blog Rails 8 platform (Beta skeleton). See [`docs/project-context.md`](docs/project-context.md) and [`docs/performance-budget.md`](docs/performance-budget.md).

## Requirements

- Ruby **4.0.10** (see `.ruby-version`)
- SQLite 3
- No Node / JS bundler required (importmaps + Propshaft)

## Boot (development)

```bash
bin/setup          # bundle + credentials (if needed) + db:prepare
bin/rails db:seed  # creates admin@example.com / change-me-now
bin/rails server   # http://127.0.0.1:3000
```

- Public root: `/`
- Health check: `/up`
- Sign in: `/session/new`

Override the seed admin with `MARMALADE_ADMIN_EMAIL` and `MARMALADE_ADMIN_PASSWORD`.

Copy [`.env.example`](.env.example) to `.env` for optional local env vars. Never commit `.env` or `config/master.key`.

## Site URL

Set the public **Site URL** in Admin → Site settings (e.g. `https://example.com`), or set env `MARMALADE_SITE_URL` to the same origin. This drives canonical/OG/sitemap/robots/feed/share absolute URLs so they are not stuck on `127.0.0.1:3000`. Leave blank in local development to keep the request host.

## Production notes

- SQLite WAL is enabled via `config/database.yml` pragmas.
- Solid Cache + Solid Queue use separate SQLite files in production; Kamal sets `SOLID_QUEUE_IN_PUMA=true` so jobs run inside Puma (one process).
- Provide `RAILS_MASTER_KEY` (or a local gitignored `config/master.key`) in production. Generate credentials locally with `bin/setup` or `bin/rails credentials:edit`.

## Deploy (Railway)

1. Create a new Railway project from this repo (Dockerfile is included).
2. Set env:
   - `RAILS_MASTER_KEY` — from your local `config/master.key` after `bin/setup` / `credentials:edit` (do not commit the key)
   - `MARMALADE_SITE_URL` — your public origin, e.g. `https://example.com` (or set Site URL in Admin after first boot)
3. Use a persistent volume for `/rails/storage` (SQLite + Active Storage).
4. Run migrations on release (`bin/rails db:prepare`), then seed once if you need the bootstrap admin.
5. Point the Railway public domain at the service; keep `MARMALADE_SITE_URL` / Site URL matched to that HTTPS origin.

Kamal remains supported via `config/deploy.yml`; copy [`.kamal/secrets.example`](.kamal/secrets.example) to `.kamal/secrets` (gitignored) for registry/master-key wiring.

## License

MIT — see [`LICENSE`](LICENSE).
