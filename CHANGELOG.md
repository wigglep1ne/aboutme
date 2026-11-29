# Changelog

## [Unreleased]

### Changed

- Pin the shared Hugo theme at v0.1.3 and manage its obfuscator as a Go tool dependency.
- Replace the Node.js asset fingerprint updater with a Bash script used by the build and Docker pipelines.
- Install Hugo 0.170.1 with a verified checksum when the build image provides another version.
- Configure the profile homepage and contact form through Hugo parameters and use the shared theme layouts and archetypes.

### Fixed

- Download the pinned theme and Go build tools before building the site.

## [0.1.1] — 2026-06-27

### Added

- Social links in footer (GitHub, LinkedIn, Twitter, Reddit)
- SEO meta tags (Open Graph, Twitter Card, JSON-LD, canonical)
- Umami analytics support
- Favicon set (ICO, SVG, PNG, apple-touch-icon, webmanifest)
- Componentized layout (partials for head, header, footer, SEO, umami)
- External CSS via Hugo Pipes with minification and fingerprinting
- Dark mode pre-load script for no-flash theme switching

## [0.1.0] — 2026-06-27

### Added

- Home page with name and email
- About page
- Contact page with Formbold integration
- PGP public key display with copy and download
- Dark mode with system preference detection and manual toggle
- Responsive navbar with brand name and navigation links
- Footer with copyright
- Hugo static site scaffold (zero JS framework)
- Not zoomable on mobile viewport
