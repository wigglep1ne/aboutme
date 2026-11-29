# wigglep1ne.github.io

Personal page [wigglep1ne.dev](https://wigglep1ne.dev). Read posts at [blog.wigglep1ne.dev](https://blog.wigglep1ne.dev).

Built with [Hugo](https://gohugo.io) and the shared [wigglep1ne theme](https://github.com/wigglep1ne/theme).

## Quick start

```sh
HUGO_MODULE_REPLACEMENTS="github.com/wigglep1ne/theme -> $PWD/../theme" hugo server
```

Open [http://localhost:1313](http://localhost:1313).

## Build

```sh
bash scripts/build.sh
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
├── go.mod               # Hugo module project
├── go.sum               # Pinned checksums for Hugo modules and Go tools
├── hugo.toml            # Site config and pinned shared theme
├── content/             # Home, about, and contact pages
├── static/static/pgp/   # Public PGP key
└── scripts/             # Build and asset fingerprinting
```

Layouts, archetypes, navigation, metadata, styles, scripts, and favicons come from [wigglep1ne/theme](https://github.com/wigglep1ne/theme). The homepage links, contact form, endpoint, fields, and PGP settings are configured in `hugo.toml`.

## Features

- Zero JavaScript framework — vanilla HTML and theme assets
- Dark mode with system preference detection and toggle
- Contact form with optional client-side PGP message encryption
- Links to the separate blog at `blog.wigglep1ne.dev`
- Responsive layout with browser zoom enabled

## License

GPLv3 — see [LICENSE.txt](LICENSE.txt).
