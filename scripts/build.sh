#!/usr/bin/env bash
set -euo pipefail

# Cloudflare Workers Builds settings (configure in the Worker dashboard):
#   Build command: bash scripts/build.sh
#   Deploy command: npx --yes wrangler@4 deploy --config wrangler.toml
#   Build variables: HUGO_VERSION=0.170.1, GO_VERSION=1.27.4

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

local_theme="$repo_root/../theme"
if [ -f "$local_theme/go.mod" ] && [ -z "${HUGO_MODULE_REPLACEMENTS:-}" ]; then
    export HUGO_MODULE_REPLACEMENTS="github.com/wigglep1ne/theme -> $local_theme"
fi

expected_hugo_version="${HUGO_VERSION:-0.170.1}"
actual_hugo_version="$(hugo version | awk '{print $2}' | sed -E 's/^v//; s/[-+].*$//')"
if [ "$actual_hugo_version" != "$expected_hugo_version" ]; then
    printf 'Hugo version mismatch: expected %s; Cloudflare Workers Builds must set HUGO_VERSION=%s (found %s).\n' \
        "$expected_hugo_version" "$expected_hugo_version" "${actual_hugo_version:-unknown}" >&2
    exit 1
fi
echo "Using Hugo $actual_hugo_version"

expected_go_version="${GO_VERSION:-1.27.4}"
actual_go_version="$(go version | awk '{print $3}' | sed 's/^go//')"
if [ "$actual_go_version" != "$expected_go_version" ]; then
    printf 'Go version mismatch: expected %s; Cloudflare Workers Builds must set GO_VERSION=%s (found %s).\n' \
        "$expected_go_version" "$expected_go_version" "${actual_go_version:-unknown}" >&2
    exit 1
fi
echo "Using Go $actual_go_version"

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

dart_sass_version="1.108.0"
dart_sass_sha256="e608a6a633af36ab518919b502581d891d50a05e3adf5bd541e977ab6a4a92a1"
dart_sass_archive="$work_dir/dart-sass.tar.gz"
curl --fail --silent --show-error --location \
    "https://github.com/sass/dart-sass/releases/download/${dart_sass_version}/dart-sass-${dart_sass_version}-linux-x64.tar.gz" \
    --output "$dart_sass_archive"
if command -v sha256sum >/dev/null 2>&1; then
    printf '%s  %s\n' "$dart_sass_sha256" "$dart_sass_archive" | sha256sum --check --status
else
    printf '%s  %s\n' "$dart_sass_sha256" "$dart_sass_archive" | shasum -a 256 --check --status
fi
tar -xzf "$dart_sass_archive" -C "$work_dir"
export PATH="$work_dir/dart-sass:$PATH"
sass --version

echo "Building Hugo site"
hugo --minify --environment production --cleanDestinationDir \
    --config hugo.toml --logLevel info

echo "Obfuscating generated site assets"
if [ -f "$local_theme/cmd/obfuscate/main.go" ]; then
    (cd "$local_theme" && GOPROXY=direct go run ./cmd/obfuscate -verbose "$repo_root/public")
else
    GOPROXY=direct go run github.com/wigglep1ne/theme/cmd/obfuscate@v0.1.1 -verbose ./public
fi

echo "Refreshing generated stylesheet fingerprints"
node scripts/refresh-asset-fingerprints.js ./public

echo "Cloudflare build complete: $(find public -type f | wc -l | tr -d ' ') files"
