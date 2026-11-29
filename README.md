# wigglep1ne.github.io

Personal page [wigglep1ne.dev](https://wigglep1ne.dev). Read posts at [blog.wigglep1ne.dev](https://blog.wigglep1ne.dev).

Built with [Hugo](https://gohugo.io) — a fast, zero-dependency static site generator.

## Quick start

```sh
hugo server
```

Open [http://localhost:1313](http://localhost:1313).

## Build

```sh
hugo --minify --environment production
```

Output lands in `public/`.

## Cloudflare Workers

The site deploys as Workers Static Assets using `wrangler.toml`. In the Worker’s **Settings → Builds**, configure:

- Build command: `bash scripts/build.sh`
- Deploy command: `npx --yes wrangler@4 deploy --config wrangler.toml`
- Build variables: `HUGO_VERSION=0.170.1`, `GO_VERSION=1.27.4`

The Worker name in the Cloudflare dashboard must match `name` in `wrangler.toml`. The config serves only `wigglep1ne.dev`; the `workers.dev` and version URL endpoints are disabled.

## Structure

```
├── hugo.toml            # Site config (params, contact form, etc.)
├── content/             # Pages (home, about, contact)
├── layouts/             # Templates (base, partials, contact)
│   ├── _default/        # baseof, list, single
│   ├── partials/        # header, footer
│   └── contact/         # contact page layout
├── static/              # Static assets (PGP key, etc.)
└── archetypes/          # Default front matter
```

## Features

- Zero JavaScript framework — vanilla HTML + minimal inline JS
- Dark mode with system preference detection and toggle
- Contact form with optional client-side PGP message encryption
- Links to the separate blog at `blog.wigglep1ne.dev`
- Not zoomable on mobile (`user-scalable=no`)

## License

GPLv3 — see [LICENSE.txt](LICENSE.txt).
