# Performance budget (draft)

Target: plain server-rendered HTML that feels instant on a small VPS. No page cache or CDN in the Beta — budget assumes origin HTML + assets.

| Metric | Budget (draft) | Notes |
|--------|----------------|-------|
| TTFB (HTML, warm) | ≤ 200 ms | Home and single post on modest hardware; exclude cold boot |
| Document weight (HTML) | ≤ 50 KB gzipped | Post body excluded from hard cap; chrome/layout should stay lean |
| CSS (theme + platform) | ≤ 40 KB gzipped | Default theme ports ~23 KB `style.css`; leave headroom |
| JS (public) | ≤ 30 KB gzipped | Hotwire + theme infinite-scroll only; EasyMDE stays admin-only |
| Lighthouse Performance | ≥ 90 | Mobile, simulated mid-tier; no page cache |
| LCP | ≤ 2.5 s | Dominated by featured image when present — use resized JPEGs + `srcset` |
| CLS | ≤ 0.1 | Reserve image dimensions; avoid late-injected chrome |

## CI (later)

Add a CI job that fails on budget regressions once posts/themes exist (e.g. Lighthouse CI or a weight check on built assets). Skeleton does not enforce this yet.
